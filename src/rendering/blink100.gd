extends RefCounted
## Pure actor-local timing. Frame rate, paused frames and jumps in a
## cutscene must not change the direction or speed of an eyelid.


# The reference time is the first instant the two lid margins meet.
# A short hold leaves at least one fully closed sample at 30 Hz.
static func pulse(since: float, phase: float) -> float:
	if since<=-.09 or since>=.23:
		return .0
	var down := .071+.011*sin(phase*1.73)
	var hold := .042+.006*cos(phase*1.31)
	var up := .144+.022*sin(phase*.97+.83)
	return travel(since,down,hold,up)


static func travel(since: float, down: float, hold: float, up: float) -> float:
	if since<.0:
		return smoothstep(-down,.0,since)
	# Reopen briskly, then ease through the last part of the travel.
	var u := clampf((since-hold)/up,.0,1.)
	return 1.-smoothstep(.0,1.,u*(1.46-.46*u))


# Translate an entire blink in time instead of deliberately changing
# the speed of closure whenever the interval between looks changes.
# Event zero stays on the first cue authored for the actor.
static func event(clock: float, phase: float, interval: float, first: float) -> Vector2:
	var span := maxf(2.8,interval)
	var index := floorf((clock-first)/span+.5)
	var shift := .0
	if index!=.0:
		shift = span*(.124*sin(2.37*index+phase)+.056*sin(1.13*index-.61*phase))
		if index<.0:
			shift = minf(shift,span-first-.65)
	return Vector2(clock-first-index*span-shift,index)


static func closure(since: float, phase: float, index: float) -> float:
	if since<-.09 or since>.62:
		return .0
	var variation := phase+2.39*index
	# Occasionally a second, partial pass follows the full blink.
	if since>.23 and cos(1.71*variation+.49*phase)<-.929:
		return .46*pulse(since-.371,variation+2.1)
	return pulse(since,variation)


static func sample(clock: float, phase: float, interval: float, first: float) -> float:
	var gaze := event(clock,phase,interval,first)
	return closure(gaze.x,phase,gaze.y)
