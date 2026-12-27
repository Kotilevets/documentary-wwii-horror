extends RefCounted
## Pure, seekable tracks. A frame is 10 ms. Silence outside the clip is
## deliberate so skipping and scrubbing don't leave a mouth half open.
const Gaze := preload("res://src/rendering/gaze95.gd")
const TRACKS := "res://assets/data/performance84.json"
const FPS := 100.
const Mood := preload("res://src/rendering/mood89.gd")
const Contact := preload("res://src/rendering/oral_contact90.gd")
const LINE := &"_line90"
const TIME := &"_line_time90"
const TRAVEL := &"excursion90"
# Upper/lower lip seal, rounding (-spread), tooth/lower lip, tongue lift.
# Order matches syllables86.py. The two closed positions are
# distinguished acoustically (voiced m versus p/b) and in cheek tension.
const KEYS := [
	Vector4.ZERO, Vector4(1.,.04,0.,0.), Vector4(.91,.18,0.,0.),
	Vector4(.0,-.14,1.,.0), Vector4(.0,-.67,.11,.52),
	Vector4(.0,-.16,.0,1.), Vector4(.0,-.17,.0,.0),
	Vector4(.0,.69,.0,.0), Vector4(.0,-1.,.0,.15), Vector4(.0,.06,.0,.26),
	# Tight у, open е, postalveolar ш/ж and ч/щ, reduced а/о, back ы.
	Vector4(.0,1.,.0,.0), Vector4(.0,-.61,.0,.21),
	Vector4(.0,.57,.07,.45), Vector4(.0,.26,.12,.76),
	Vector4(.0,-.03,.0,.06), Vector4(.0,-.30,.0,.08)
]
static var _tracks: Dictionary = {}


static func tracks() -> Dictionary:
	if _tracks.is_empty():
		_tracks = JSON.parse_string(FileAccess.get_file_as_string(TRACKS))
	return _tracks


static func _key(s: String, i: int) -> Vector4:
	if i<0 or i>=s.length():
		return Vector4.ZERO
	var c := s.unicode_at(i)
	return KEYS[c-48 if c<=57 else c-55]


static func lips(id: String, seconds: float) -> Vector4:
	if seconds<0. or id.is_empty():
		return Vector4.ZERO
	var row: Array = tracks().get(id,[])
	if row.is_empty() or seconds*FPS>=row[0].length():
		return Vector4.ZERO
	var keys: String = row[0]
	# Centre of a bin is at k+0.5. Let the rounding start before the
	# vowel. A stop releases quickly and must not smear into the vowel.
	var t := seconds*FPS-.5
	var i := floori(t)
	var alpha := t-i
	var a := _key(keys,i)
	var b := _key(keys,i+1)
	var shape := a.lerp(b,alpha)
	var left := _key(keys,i-1).lerp(a,alpha)
	var right := b.lerp(_key(keys,i+2),alpha)
	var next := _key(keys,i+3).lerp(_key(keys,i+4),alpha)
	shape = .5*shape+.22*left+.22*right+.06*next
	shape.x = smoothstep(.16,.76,shape.x)
	# The corners prepare the upcoming vowel. Avoid puckering through a
	# complete seal or flattening a short hiss between two vowels.
	# Don't anticipate a blank as though it were a neutral vowel.
	var anticipatory := .19*(1.-shape.x)*(1.-.62*shape.w)*minf(1.,absf(next.y))
	shape.y = lerpf(shape.y,next.y,anticipatory)
	shape.z *= 1.-shape.x
	return shape


static func _height(row: Array, i: int) -> float:
	if i<0 or i>=row[2].length():
		return .0
	var c: int = row[2].unicode_at(i)
	return float(c-48 if c<=57 else c-55)/15.


static func aperture(id: String, seconds: float) -> float:
	if seconds<0. or id.is_empty():
		return .0
	var row: Array = tracks().get(id,[])
	if row.size()<3 or seconds*FPS>=row[0].length():
		return .0
	var t := seconds*FPS-.5
	var i := floori(t)
	return lerpf(_height(row,i),_height(row,i+1),t-i)


# Small conjugate corrections between directed looks. The intervals vary
# with the role. Sampling the same scene time twice gives the same fixation.
# xy and z are millimetres on the cornea and pupil. w is quiet breathing.
static func micro88(clock: float, phase: float, focus: float, still := false) -> Vector4:
	return Gaze.micro(clock,phase,focus,still)


static func phrase_rest(id: String, seconds: float) -> Vector2:
	if id.is_empty() or seconds<0.:
		return Vector2.ZERO
	var row: Array = tracks().get(id,[])
	return Gaze.rest(id,seconds,row[0],FPS) if not row.is_empty() else Vector2.ZERO


# Delayed compression and release at the cheek and chin only. Never feed
# these values to the lip seal or shift the audio/viseme clock.
static func follow88(id: String, seconds: float) -> Vector3:
	if seconds<0. or id.is_empty() or not tracks().has(id) or seconds*FPS>=tracks()[id][0].length():
		return Vector3.ZERO
	var recent := lips(id,seconds-.032)
	var old := lips(id,seconds-.083)
	var delayed := recent.lerp(old,.31)
	var jaw := lerpf(aperture(id,seconds-.032),aperture(id,seconds-.083),.31)
	return Vector3(delayed.x,delayed.y,jaw)


static func speak(mat: ShaderMaterial, id: String, seconds: float) -> void:
	mat.set_shader_parameter(&"mouth84",lips(id,seconds))
	mat.set_shader_parameter(&"follow88",follow88(id,seconds))
	mat.set_meta(LINE,id)
	mat.set_meta(TIME,seconds)
	mat.set_meta(Gaze.REST,phrase_rest(id,seconds))


# A street speaker receives a track before the pose, but only the pose
# knows the actual opening after the envelope and idle gesture are set.
static func street_mouth(mat: ShaderMaterial, clock: float, opening: float) -> void:
	mat.set_shader_parameter(&"speech",opening)
	var id: String = mat.get_meta(LINE,"")
	if id.is_empty() and opening<=.0001:
		Contact.reset(mat)
		return
	var cue := Vector4.ZERO
	if not id.is_empty():
		cue = mat.get_shader_parameter(&"mouth84")
		clock = mat.get_meta(TIME)
	Contact.drive(mat,clock,cue,opening,8.35,id)


# Monochrome guards have a single, per-head material on a shared mesh.
# Envelopes and breathing have no consonant track, only opening.
static func guard_mouth(head: MeshInstance3D, clock: float, opening: float) -> void:
	head.set_instance_shader_parameter(&"joint",Vector4(opening,0.,0.,0.))
	var mat := head.material_override as ShaderMaterial
	if mat:
		Contact.drive(mat,clock,Vector4.ZERO,opening,16.)


static func expression(time: float, warmth: float, worry: float, focus: float, phase: float) -> Vector4:
	# Two short impulses in the brow; the corners release more slowly.
	# All follow the scene clock. No wall-clock drift in a freeze frame.
	var t := time+phase
	# Individual pauses vary across repeated phrases instead of landing on
	# a metronome. Both pulse boundaries have zero slope.
	var beat := fposmod(t+.117*sin(.93*t+phase)+.061*sin(1.47*t),5.61)
	var query := smoothstep(.0,.18,beat)*(1.-smoothstep(.28,.92,beat))
	var release := smoothstep(1.3,1.56,beat)*(1.-smoothstep(1.81,2.56,beat))
	var active := clampf(.16+.84*focus,.0,1.)
	var brow := active*(.53*query+.21*release+.15*sin(t*1.67))
	var uneven := active*(.52*sin(t*.83+.37)+.33*query-.24*release)
	return Vector4(clampf(warmth,-1.,1.),clampf(worry,.0,1.),brow,uneven)


static func stage(mat: ShaderMaterial, t: float, smile: float, worry: float, focus: float, phase := .0,
		emphasis := .0, source: Node = null) -> void:
	var still := GameState.flag("reduce_motion")
	var goal := expression(t,smile,worry,focus,phase)
	goal.z += emphasis
	Mood.direct(mat,t,goal,still)
	# Listener and speaker may both notice a pause, even on a silent
	# viseme. They never share mouth controls or a movement phase.
	var rest: Vector2 = source.get_meta(Gaze.REST,Vector2.ZERO) if source else mat.get_meta(Gaze.REST,Vector2.ZERO)
	mat.set_shader_parameter(&"living88",Gaze.micro(t,phase+Gaze.identity(mat),focus,still,rest))


# Scope each dialogue to its own scene, including SubViewports. The
# actor's own envelope identifies the speaker in a two-person shot.
const DIALOGUE := &"performance84"


const JAW := &"aperture85"
const FOLLOW := &"follow88"
static var _delay := -1.


static func playback(player: Node, fallback: float) -> float:
	# A paused scene, a scripted capture or a seek must be reproducible.
	# During interactive playback account for audio already mixed but not
	# yet heard. AudioServer's device query is expensive, cache its result.
	if not player or fallback<.0 or Player.is_scripted_run() or AudioServer.get_driver_name()=="Dummy":
		return fallback
	if not player.playing or player.stream_paused:
		return fallback
	if _delay<.0:
		_delay = clampf(AudioServer.get_output_latency(),.0,.22)
	var at: float = player.get_playback_position()+AudioServer.get_time_since_last_mix()-_delay
	return maxf(.0,at) if absf(at-fallback)<.27 else fallback


static func mark(scene: Node, id: String, moment: float, player: Node = null) -> void:
	var present := not id.is_empty() and tracks().has(id)
	var at := playback(player,moment) if present else -.1
	scene.set_meta(LINE,id if present else "")
	scene.set_meta(TIME,at)
	scene.set_meta(Gaze.REST,phrase_rest(id,at))
	var cue := lips(id,at)
	var jaw := aperture(id,at) if present else -1.
	var delayed := follow88(id,at) if present else Vector3.ZERO
	if not scene.has_meta(FOLLOW) or scene.get_meta(FOLLOW)!=delayed:
		scene.set_meta(FOLLOW,delayed)
	if not scene.has_meta(DIALOGUE) or scene.get_meta(DIALOGUE)!=cue:
		scene.set_meta(DIALOGUE,cue)
	if not scene.has_meta(JAW) or scene.get_meta(JAW)!=jaw:
		scene.set_meta(JAW,jaw)


static func _dialogue(actor: Node) -> Node:
	var parent := actor
	while parent:
		if parent.has_meta(DIALOGUE):
			return parent
		parent = parent.get_parent()
	return null


static func cue_for(actor: Node) -> Vector4:
	var parent := _dialogue(actor)
	return parent.get_meta(DIALOGUE) if parent else Vector4.ZERO


static func speaker_level(scene: Node, envelope: float) -> float:
	# Call only on the line assigned to the pictured speaker. A coarse
	# envelope can hit zero in the middle of a consonant. The articulators
	# still move, even before the first sound in a word is audible.
	var source := _dialogue(scene)
	if not source or source.get_meta(JAW,-1.)<.0:
		return envelope
	var cue: Vector4 = source.get_meta(DIALOGUE)
	var jaw: float = source.get_meta(JAW)
	return maxf(envelope,maxf(.16*cue.length(),jaw*.51))


static func shape(actor: Node, mat: ShaderMaterial, voice: float, control := &"speech",
		clock := -.1) -> void:
	# Only the speaker borrows the line. Idle smiles, a sip, a laugh or
	# a whistle have their own jaw pose and do not belong to this track.
	var parent := _dialogue(actor) if voice>.001 else null
	var cue: Vector4 = parent.get_meta(DIALOGUE) if parent else Vector4.ZERO
	mat.set_shader_parameter(&"mouth84",cue)
	mat.set_shader_parameter(&"follow88",parent.get_meta(FOLLOW,Vector3.ZERO) if parent else Vector3.ZERO)
	var id := ""
	var opening: Variant = mat.get_shader_parameter(control)
	if parent:
		var jaw: float = parent.get_meta(JAW,-1.)
		if jaw>=.0:
			mat.set_shader_parameter(control,jaw)
			opening = jaw
			id = parent.get_meta(LINE,"")
			clock = parent.get_meta(TIME,clock)
	# The jaw also follows a sip, a whistle or a laugh without a line.
	var level := clampf(float(opening) if opening!=null else voice,.0,1.)
	var travel: Variant = mat.get_shader_parameter(TRAVEL)
	Contact.drive(mat,clock,cue,level,float(travel) if travel!=null else 8.35,id)


static func react(actor: Node, mat: ShaderMaterial, clock: float, voice: float, smile: float,
		worry: float, phase := .0, control := &"speech") -> void:
	shape(actor,mat,voice,control,clock)
	stage(mat,clock,smile,worry,.42+.45*clampf(voice,.0,1.),phase,.0,_dialogue(actor))
