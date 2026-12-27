extends RefCounted
## Pure, seekable tracks. A frame is 25 ms. Silence outside the clip is
## deliberate so skipping and scrubbing don't leave a mouth half open.
const TRACKS := "res://assets/data/performance84.json"
const FPS := 40.
# Upper/lower lip seal, rounding (-spread), tooth/lower lip, tongue lift.
# Order matches bake_performance84.py. The two closed positions are
# distinguished acoustically (voiced m versus p/b) and in cheek tension.
const KEYS := [
	Vector4.ZERO, Vector4(1.,.04,0.,0.), Vector4(.91,.18,0.,0.),
	Vector4(.0,-.17,1.,.0), Vector4(.0,-.66,.25,.19),
	Vector4(.0,-.16,.0,1.), Vector4(.0,-.17,.0,.0),
	Vector4(.0,1.,.0,.0), Vector4(.0,-1.,.0,.15), Vector4(.0,.06,.0,.26)
]
const GAPE := [0.,.02,.04,.18,.17,.35,.96,.58,.41,.38]
static var _tracks: Dictionary = {}


static func tracks() -> Dictionary:
	if _tracks.is_empty():
		_tracks = JSON.parse_string(FileAccess.get_file_as_string(TRACKS))
	return _tracks


static func _key(s: String, i: int) -> Vector4:
	if i<0 or i>=s.length():
		return Vector4.ZERO
	return KEYS[s.unicode_at(i)-48]


static func lips(id: String, seconds: float) -> Vector4:
	if seconds<0. or id.is_empty():
		return Vector4.ZERO
	var row: Array = tracks().get(id,[])
	if row.is_empty() or seconds*FPS>=row[0].length():
		return Vector4.ZERO
	var keys: String = row[0]
	var t := seconds*FPS+.42
	var i := floori(t)
	# Anticipate the next shape with a neighbouring sample on either
	# side. Hold a plosive seal through the small acoustic gap.
	var a := _key(keys,i)
	var b := _key(keys,i+1)
	var shape := a.lerp(b,smoothstep(.0,1.,t-i))
	shape = .79*shape+.105*(_key(keys,i-1)+_key(keys,i+2))
	shape.x = smoothstep(.18,.79,shape.x)
	return shape


static func _height(row: Array, i: int) -> float:
	if i<0 or i>=row[0].length():
		return .0
	var c: int = row[1].unicode_at(i)
	var energy := float(c-48 if c<=57 else c-55)/15.
	return float(GAPE[row[0].unicode_at(i)-48])*smoothstep(.0,.68,energy)


static func aperture(id: String, seconds: float) -> float:
	if seconds<0. or id.is_empty():
		return .0
	var row: Array = tracks().get(id,[])
	if row.is_empty() or seconds*FPS>=row[0].length():
		return .0
	var t := seconds*FPS
	var i := floori(t)
	var a := lerpf(_height(row,i),_height(row,i+1),t-i)
	return a*.77+.115*(_height(row,i-1)+_height(row,i+2))


static func speak(mat: ShaderMaterial, id: String, seconds: float) -> void:
	mat.set_shader_parameter(&"mouth84",lips(id,seconds))


static func expression(time: float, warmth: float, worry: float, focus: float, phase: float) -> Vector4:
	# Two short impulses in the brow; the corners release more slowly.
	# All follow the scene clock. No wall-clock drift in a freeze frame.
	var t := time+phase
	var beat := fposmod(t,5.61)
	var query := smoothstep(.0,.18,beat)*(1.-smoothstep(.28,.92,beat))
	var release := smoothstep(1.3,1.56,beat)*(1.-smoothstep(1.81,2.56,beat))
	var active := clampf(.16+.84*focus,.0,1.)
	var brow := active*(.53*query+.21*release+.15*sin(t*1.67))
	var uneven := active*(.52*sin(t*.83+.37)+.33*query-.24*release)
	return Vector4(clampf(warmth,-1.,1.),clampf(worry,.0,1.),brow,uneven)


static func stage(mat: ShaderMaterial, t: float, smile: float, worry: float, focus: float, phase := .0) -> void:
	mat.set_shader_parameter(&"action84",expression(t,smile,worry,focus,phase))


# Scope each dialogue to its own scene, including SubViewports. The
# actor's own envelope identifies the speaker in a two-person shot.
const DIALOGUE := &"performance84"


static func mark(scene: Node, id: String, moment: float) -> void:
	var cue := lips(id,moment)
	if not scene.has_meta(DIALOGUE) or scene.get_meta(DIALOGUE)!=cue:
		scene.set_meta(DIALOGUE,cue)


static func cue_for(actor: Node) -> Vector4:
	var parent := actor
	while parent:
		if parent.has_meta(DIALOGUE):
			return parent.get_meta(DIALOGUE)
		parent = parent.get_parent()
	return Vector4.ZERO


static func react(actor: Node, mat: ShaderMaterial, clock: float, voice: float, smile: float,
		worry: float, phase := .0) -> void:
	var loud := clampf(voice,.0,1.)
	var cue := cue_for(actor) if loud>.001 else Vector4.ZERO
	mat.set_shader_parameter(&"mouth84",cue)
	stage(mat,clock,smile,worry,.42+.45*loud,phase)
