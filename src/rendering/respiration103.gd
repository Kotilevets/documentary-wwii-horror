extends RefCounted
## Thoracic wall displacement in two modes. A fixed history of the scene
## clock keeps the resting cycle reproducible when entering mid-dialogue.
## Effort and speech have separate state for each performer.

# Integrated triangular basis weights for the critically damped impulse
# w*w*t*exp(-w*t). Sample pressure every 100 ms through 700 ms and hold
# the oldest sample beyond that. Rib cage w=17/s, abdominal wall w=8/s.
const RESPONSE := [
	Vector2(.22113,.07265), Vector2(.48727,.26323), Vector2(.21105,.25453),
	Vector2(.06085,.17559), Vector2(.01519,.10641), Vector2(.00352,.06017),
	Vector2(.00078,.03259), Vector2(.00021,.03483)
]


class Drive:
	var air := Vector2.ZERO
	var is_child := false
	var clock := -INF
	var seeded := false
	var phase := .0
	var request := Vector2.ZERO
	var strain := Vector2.ZERO
	var velocity := Vector2.ZERO

	func integrate(t: float, shift: float, load_at: Vector2, young: bool) -> Vector2:
		var dt := t-clock
		if dt<.0 or dt>.38 or shift!=phase or (dt==.0 and seeded):
			# A builder can fit the costume in a neutral pose, then apply
			# the opening shot at the very same time, before time advances.
			seeded = true
			strain = load_at
			velocity = Vector2.ZERO
			phase = shift
		elif dt<.00005:
			return strain
		else:
			seeded = false
		if not seeded and (request!=load_at or strain!=load_at or velocity!=Vector2.ZERO):
			# Exact solution of x'' + 2 w x' + w² x = w² target over a
			# linear ramp. The current velocity survives an effort change.
			var w := 13.8 if young else 11.6
			var rate := (load_at-request)/dt
			var offset := rate*(2./w)
			var a := strain-request+offset
			var b := velocity-rate+w*a
			var decay := exp(-w*dt)
			strain = load_at-offset+(a+b*dt)*decay
			velocity = rate+(b-w*(a+b*dt))*decay
		clock = t
		request = load_at
		return strain


static func solve(actor: Object, t: float, phase: float, effort: float, talking: float,
		child: bool, still: bool, slot := &"_respiratory104") -> Vector2:
	if still:
		if actor.has_meta(slot):
			actor.remove_meta(slot)
		return Vector2.ZERO
	if not actor.has_meta(slot):
		actor.set_meta(slot,Drive.new())
	var drive: Drive = actor.get_meta(slot)
	var force := drive.integrate(t,phase,Vector2(clampf(effort,.0,1.),clampf(talking,.0,1.)),child)
	drive.air = cycle(t,phase,force.x,force.y,child,false)
	drive.is_child = child
	return drive.air


static func cycle(t: float, phase: float, effort: float, talking: float,
		child: bool, still: bool) -> Vector2:
	if still:
		return Vector2.ZERO
	var pace := (2.03 if child else 1.57)+.128*sin(phase*1.83+.41)
	var now := t*pace+phase
	var work := clampf(effort,0.,1.)
	var voice := clampf(talking,0.,1.)
	var crest := .362-.032*work
	var end := .877+.04*work
	var response := Vector2.ZERO
	# Both walls respond to the same drive. A slower abdominal mode
	# continues to expand for part of the upper chest's release.
	var interval := pace*(.083 if child else .1)
	for i in RESPONSE.size():
		var a := now-interval*i
		var u := fposmod((a+.24*sin(.313*a)+.106*sin(.681*a-.34))/TAU,1.)
		var exhale := smoothstep(crest,end,u)
		var pressure := smoothstep(.0,crest,u)*(1.-exhale)*(1.-.24*exhale)
		response += RESPONSE[i]*(pressure*(.792+.296*work+.056*sin(.489*a-.54)))
	# Exertion recruits the upper chest. During a spoken breath, a little
	# of the load moves to the lower wall instead of restarting the cycle.
	return response*Vector2(.992+.048*work-.081*voice,
			(1.034 if child else .926)-.071*work+.034*voice)
