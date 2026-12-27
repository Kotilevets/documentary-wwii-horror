extends RefCounted
## Pure functions of scene time. The only shared cache is the list of
## internal rests in each recording, never a performer's position.
const REST := &"_phrase_rest95"
const Blink := preload("res://src/rendering/blink100.gd")
static var _rests: Dictionary = {}


# Project the offset from the middle of the nose to either eye onto
# the ocular surface. Limit the near distance when a prop touches a face.
static func vergence(distance: float, attention := 1.) -> float:
	return .42*clampf(attention,.0,1.)/maxf(distance,.53)


static func identity(mat: ShaderMaterial) -> float:
	var profile: Variant = mat.get_shader_parameter(&"relief94")
	if profile is Vector4:
		return fposmod(profile.x*2.399963,TAU)
	return .0


# The alignment labels a blank viseme as '0'. Exclude leading/trailing
# silence, single consonants and short spaces inside a word. Seconds.
static func gaps(keys: String, fps: float) -> Array[Vector2]:
	var result: Array[Vector2] = []
	var last := -ceili(2.*fps)
	var first := -1
	for i in keys.length():
		if keys.unicode_at(i)==48:
			if first<0:
				first = i
		elif first>=0:
			# Select on whole frames so exactly 220 ms at 100 Hz
			# is treated alike near the start and end of a clip.
			if first>roundi(.25*fps) and i-first>=roundi(.22*fps) and first-last>roundi(1.18*fps):
				result.append(Vector2(first/fps,i/fps))
				last = i
			first = -1
	return result


# Signed change of fixation and slower pupil response. Restart from the
# absolute clip position after a seek. Both components vanish at the ends.
static func rest(id: String, seconds: float, keys: String, fps: float) -> Vector2:
	if seconds<0. or id.is_empty() or seconds*fps>=keys.length():
		return Vector2.ZERO
	if not _rests.has(id):
		_rests[id] = gaps(keys,fps)
	var intervals: Array[Vector2] = _rests[id]
	for i in intervals.size():
		var pair := intervals[i]
		var start := pair.x-.065
		var end := minf(pair.y-.028,start+.59)
		if seconds<start:
			break
		if seconds<end:
			var shift := smoothstep(start,start+.081,seconds)*(1.-smoothstep(end-.093,end,seconds))
			var release := smoothstep(start,start+.17,seconds)*(1.-smoothstep(end-.16,end,seconds))
			return Vector2(shift if i%2==0 else -shift,release)
	return Vector2.ZERO


# Alternate short holds and longer inspections of one point. The time
# warp is monotonic. A quintic sweep joins the targets at zero speed,
# with a small correction proportional to the distance actually moved.
static func fixation(clock: float, phase: float, fine := false) -> Vector2:
	var t := clock+phase
	var beat := t+.24*sin(.91*t+phase)+.118*sin(1.59*t-.65*phase)+.021*sin(4.37*t)
	var rate := 1.87 if fine else .79
	var key := floorf(beat*rate)
	var since := beat-key/rate
	var x := 2.71*key+.44*sin(1.47*key)+phase
	var y := 4.31*key-.68*phase
	var a := Vector2(sin(2.71*(key-1.)+.44*sin(1.47*(key-1.))+phase),sin(y-4.31))
	var b := Vector2(sin(x),sin(y))
	var span := minf(1.,a.distance_to(b)*.44)
	var duration := (.055 if fine else .072)+.029*span
	var u := clampf(since/duration,0.,1.)
	var advance := u*u*u*(10.+u*(6.*u-15.))
	var settle := .043*span*(advance-smoothstep(duration,duration+.066,since))
	var size := Vector2(.17,.089) if fine else Vector2(.447,.236)
	return a.lerp(b,advance+settle)*size


# Both eyes share the fixation. Pupil variation and breath use slower
# clocks. Suppress the small wander when looking directly at someone.
static func micro(clock: float, phase: float, focus: float, still: bool,
		pause := Vector2.ZERO) -> Vector4:
	if still:
		return Vector4.ZERO
	var t := clock+phase
	var attentive := clampf(focus,.0,1.)
	var drift := Vector2(sin(3.13*t+phase),cos(3.84*t))*.018
	var offset := (fixation(clock,phase,true)+drift)*lerpf(1.,.51,attentive)
	var pupil := .055*sin(1.81*t)+.024*sin(3.27*t+phase)
	if pause!=Vector2.ZERO:
		var side := 1. if sin(phase+.39)>=0. else -1.
		offset *= 1.-.73*pause.y
		offset += Vector2(.54*side*pause.x,-.31*absf(pause.x))*(1.-.27*attentive)
		pupil -= .044*pause.y
	return Vector4(offset.x,offset.y,pupil,sin(1.31*t+.28*sin(.74*t)))


# Street characters without a dedicated blink track. Move to the next
# fixation behind the lid. Restore the authored aim after a short hold.
# Head tracking is deliberately outside this function.
static func street(clock: float, phase: float, aim: Vector2, tension: float,
		pause: Vector2, still: bool) -> Vector3:
	var period := 3.64+.47*sin(phase)
	var first := period*(.43+.23*sin(1.93*phase))
	var tick := Blink.event(clock,phase,period,first)
	var k := tick.y
	var elapsed := tick.x
	var blink := Blink.closure(elapsed,phase,k)
	var look := aim+Vector2(.0,-.57*tension)
	if not still:
		var free := 1.-smoothstep(.46,2.1,aim.length())
		# The most displaced cue is .18 cycles from its nominal time.
		# Release the fixation before the next cue takes ownership.
		var end := minf(.84+.28*sin(2.44*k-.77*phase),period*.31)
		var turn := smoothstep(-.028,.051,elapsed)*(1.-smoothstep(end-.101,end,elapsed))
		var next := Vector2(.79*sin(2.18*k+phase),.34*cos(3.07*k-phase))
		var scan := fixation(clock,phase)
		var weight := free*(1.-.82*pause.y)
		look += scan.lerp(next,turn)*weight*(1.-.76*blink)
		# A brief lower gaze at a speech pause narrows the aperture,
		# but never turns an existing blink into a second full blink.
		blink += .136*pause.y*(1.-blink)*free
	look = look.limit_length(3.43)
	return Vector3(look.x,look.y,blink)
