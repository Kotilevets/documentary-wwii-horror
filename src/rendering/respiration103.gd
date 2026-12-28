extends RefCounted
## Analytic displacement relative to the resting cut of the clothes.
## Components are rib lift and lower expansion. No per-frame integration,
## so scrubbing dialogue, pausing and replaying a shot give the same pose.


static func _volume(u: float, peak: float, end: float) -> float:
	var p := fposmod(u,1.)
	# An eased intake and a slower release with a shallow tail.
	var rise := smoothstep(.0,peak,p)
	var exhale := smoothstep(peak,end,p)
	return rise*(1.-exhale)*(1.-.24*exhale)


static func cycle(t: float, phase: float, effort: float, talking: float,
		child: bool, still: bool) -> Vector2:
	if still:
		return Vector2.ZERO
	# Never multiply absolute time by changing exertion or a mouth cue.
	# Age and the actor's permanent phase determine their own resting rate.
	var pace := (2.03 if child else 1.57)+.128*sin(phase*1.83+.41)
	var a := t*pace+phase
	var u := (a+.24*sin(.313*a)+.106*sin(.681*a-.34))/TAU
	var work := clampf(effort,0.,1.)
	var voice := clampf(talking,0.,1.)
	var crest := .382-.031*work
	var end := .929+.048*work
	var amount := .736+.291*work+.065*sin(.489*a-.54)
	# De-emphasise rather than restart the intake over a spoken vowel.
	# The slight delay on the lower panel survives the return to rest.
	var upper := _volume(u,crest,end)*amount*(1.-.036*voice)
	var lower := _volume(u-.042,crest+.018,end+.005)*amount
	return Vector2(upper,lower*(1.04 if child else .93))
