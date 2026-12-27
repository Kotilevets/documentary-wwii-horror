extends Node3D
## Numerical regression tests on the same speech tracks as the runtime.
const Contact := preload("res://src/rendering/oral_contact90.gd")
const Acting := preload("res://src/rendering/performance84.gd")
@onready var guard = $RunGuard
var passed := 0
var failed := 0


func _ready() -> void:
	if guard.first_start():
		_run.call_deferred()


func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ",label)
	passed += int(ok)
	failed += int(not ok)


const SEAL := Vector4(1.,.04,.0,.0)
const BITE := Vector4(.0,-.14,1.,.0)
const TIP := Vector4(.0,-.16,.0,1.)
const CLOSE := Vector4(.0,.91,.0,.0)
const LINE := "way_0_1"


func _stationary() -> void:
	var s := Contact.Solver.new()
	s.sample(.0,SEAL,.25)
	check(s.pressure.x>.8 and s.pressure.y==.0,"bilabial compression")
	check(absf(s.position[2].x-s.position[7].x-1.96)<.0001,"seal clearance")
	for i in 10:
		s.sample((i+1)/60.,SEAL,.25)
	check(s.jaw>.0 and s.jaw<.32,"reaction on mobile jaw")
	s.sample(3.,BITE,.23)
	check(s.pressure.y>.63 and s.labial[2].w<-.21,"fricative bears on incisor")
	check(s.labial[2].y==.0,"no incisor drag on the opposite lip")
	s.sample(4.,TIP,.17)
	check(s.position[12].x<=1.4101 and s.pressure.z>.6,"raised tip cannot cross palate")
	check(s.lingual[2].x<-.27 and s.lingual[2].z>.04,"tongue tip and back bend separately")
	s.sample(5.,CLOSE,.41)
	check(s.pressure.length()<.005,"clearance on a rounded vowel")
	check(s.velocity[12]==Vector2.ZERO,"no impulse after cut")
	var previous := s.position[2]
	s.sample(5.+1./120.,CLOSE,.72)
	check(s.jaw<.0 and s.position[2]!=previous,"jaw inertia at sudden opening")
	var first := s.velocity[12].length()
	for k in range(2,42):
		s.sample(5.+k/120.,CLOSE,.72)
	var steady := s.jaw
	s.sample(5.+42./120.,CLOSE,.72)
	check(first>.05 and absf(s.jaw-steady)<.00001 and s.velocity[12].length()<.01,"damped equilibrium under load")
	for k in range(43,85):
		s.sample(5.+k/120.,CLOSE,.32)
	check(absf(s.jaw)<.001 and s.pressure.length()<.001,"free recovery after release")


func _impulses() -> void:
	# Independent tests use an imposed load to reach positions seldom
	# encountered in normal speech, including the exposed interlabial gap.
	var s := Contact.Solver.new()
	s.sample(.0,Vector4.ZERO,.8)
	s.position[12] = Vector2(-5.,5.1)
	s.position[7] = Vector2(-5.,1.6)
	s._origin[12] = Vector2(-5.4,5.1)
	s._origin[7] = s.position[7]
	s._soft(7,12,1)
	check(s.position[7].y<1.6 and s.position[12].y>5.1 and s._load.w>.0,"wet labial lining touches protruded tongue")
	check(s.position[7].x> -5. and s.position[12].x< -5.,"opposite tangential impulses")
	var p := s.position[7]
	s.position[7].y -= 1.
	s._soft(7,12,1)
	check(is_equal_approx(s.position[7].x,p.x),"no friction without pressure")
	s.sample(1.,Vector4.ZERO,.18)
	s.position[17] = Vector2(-6.,7.)
	s._crown(17,true,true)
	check(s.position[17].y>=8.62+s._swing.y,"back of tongue inside lower arcade")
	s.position[12] = Vector2(.0,7.)
	s._crown(12,false,true)
	check(s.position[12].y>=9.239,"tip stays behind upper incisors")
	s.sample(2.,Vector4.ZERO,.3)
	s.position[12].x += .61
	s._links()
	check(s.position[11].x>s.target[11].x and s.position[17].x>s.target[17].x,"shear propagates across and along tongue")


func _binding() -> void:
	var mat := ShaderMaterial.new()
	Contact.drive(mat,1.,SEAL,.17,8.35,LINE)
	Contact.drive(mat,1.05,BITE,.23,8.35,LINE)
	var lips: PackedVector4Array = mat.get_shader_parameter("labial90")
	var tongue: PackedVector4Array = mat.get_shader_parameter("lingual90")
	var pressure: Vector4 = mat.get_shader_parameter("pressure90")
	var jaw: float = mat.get_shader_parameter("jaw90")
	check(lips.size()==5 and tongue.size()==5 and pressure.y>.0,"uniform stations and pressure")
	Contact.drive(mat,1.05,BITE,.23,8.35,LINE)
	check(lips==mat.get_shader_parameter("labial90") and jaw==mat.get_shader_parameter("jaw90"),"paused mouth")
	Contact.drive(mat,1.05,TIP,.4,8.35,LINE)
	Contact.drive(mat,1.05,BITE,.23,8.35,LINE)
	check(lips==mat.get_shader_parameter("labial90") and pressure==mat.get_shader_parameter("pressure90"),"same-frame redirect")
	Contact.drive(mat,3.74,Vector4.ZERO,.0)
	check(mat.get_shader_parameter("pressure90")==Vector4.ZERO and mat.get_shader_parameter("jaw90")==.0,"zero gesture clears material")
	Contact.drive(mat,1.05,BITE,.23,8.35,LINE)
	check(lips==mat.get_shader_parameter("labial90"),"provisional zero of a second director")
	var other := mat.duplicate() as ShaderMaterial
	Contact.drive(other,1.07,BITE,.21,8.35,LINE)
	check(other.get_meta(Contact.STATE)!=mat.get_meta(Contact.STATE),"private dynamics after material copy")
	Contact.drive(mat,.0,BITE,.23,8.35,LINE)
	var neutral := Contact.Solver.new()
	neutral.sample(.0,BITE,.23)
	check(mat.get_shader_parameter("labial90")==neutral.labial,"rewind matches direct pose")
	Contact.drive(mat,.01,BITE,.23,8.35,"other")
	check(mat.get_shader_parameter("labial90")==neutral.labial,"no inherited velocity between speakers")
	Contact.reset(mat)
	check(not mat.has_meta(Contact.STATE) and mat.get_shader_parameter("jaw90")==.0,"cancel forgets state")
	Contact.drive(mat,1.,Vector4.ZERO,.0)
	check(not mat.has_meta(Contact.STATE),"no solver for a silent bystander")


func _frame_rate(fps: int) -> PackedVector4Array:
	var s := Contact.Solver.new()
	for i in range(fps+1):
		var t := float(i)/fps
		s.sample(t,TIP.lerp(BITE,t),lerpf(.07,.24,t))
	return s.labial


# Independent distance-to-segment check. A point on the wrong side of
# either solid stays invalid even when its distance from the axis is large.
func _hard_gap(s: Contact.Solver, i: int) -> float:
	var p := s.position[i]
	var inside := i>=10
	var r := .87 if inside else 1.58
	var upper := 8.37 if inside else 4.32
	var lower := (7.76 if inside else 6.64)+s._swing.y
	var top := maxf(.0,-2.47-p.x)
	var bottom := maxf(.0,p.x+3.09-s._swing.x)
	var d1 := maxf(.0,p.y-upper if inside else upper-p.y)
	var d2 := maxf(.0,p.y-lower if inside else lower-p.y)
	return sqrt(minf(d1*d1+top*top,d2*d2+bottom*bottom))-r


func _tracks() -> void:
	var begin := Time.get_ticks_usec()
	var samples := 0
	for line in [LINE,"way_3_1","path_2_0","wood_3_0","bank_1_0","fishing_02"]:
		var s := Contact.Solver.new()
		var limit := 7.8 if line=="fishing_02" else 8.35
		var high := .0
		var contacts := Vector3.ZERO
		var overlap := .0
		var intrusion := .0
		var safe := true
		var track: Array = Acting.tracks()[line]
		for frame in ceili(.6*track[0].length()):
			var t := frame/60.
			s.sample(t,Acting.lips(line,t),Acting.aperture(line,t),limit,line)
			for k in 20:
				intrusion = maxf(intrusion,-_hard_gap(s,k))
			for i in 5:
				overlap = maxf(overlap,1.96-s.position[i].x+s.position[i+5].x)
				var lip := s.labial[i].abs()
				var tongue := s.lingual[i].abs()
				high = maxf(high,maxf(lip[lip.max_axis_index()],tongue[tongue.max_axis_index()]))
				safe = safe and s.labial[i].is_finite() and s.lingual[i].is_finite()
			contacts=contacts.max(Vector3(s.pressure.x,s.pressure.y,s.pressure.z))
			safe=safe and s.pressure.is_finite() and s.jaw>=-.451 and s.jaw<=.511
			samples+=1
		print("RES ",line," peak_mm ",high," overlap_mm ",overlap," enamel_mm ",intrusion," contacts ",contacts)
		check(safe and high<3.5,line+" bounded correction")
		check(overlap<.0001,line+" soft tissues remain separated")
		check(intrusion<.0001,line+" contact envelope outside hard surfaces")
		check(contacts.x>.1 and contacts.y>.1 and contacts.z>.1,line+" contacts on speech")
	print("RES samples ",samples," usec/sample with validation ",(Time.get_ticks_usec()-begin)/float(samples))


func _run() -> void:
	guard.begin("Contact90")
	_stationary()
	_impulses()
	_binding()
	var base := _frame_rate(120)
	for fps in [24,30,60,144]:
		var other := _frame_rate(fps)
		check(base[2].distance_to(other[2])<.005,str(fps)+" fps fixed-step integration")
	_tracks()
	guard.end("Contact90")
	guard.finish(passed,failed)
