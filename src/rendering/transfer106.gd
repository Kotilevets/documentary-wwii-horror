extends RefCounted
## Times in seconds, mass in kg. Grip pressure can overlap, weight cannot
## be counted twice. Sample the contact clock directly, including seeks.
const STIFFNESS := 740.0
const DAMPING := .55
const DECAY := .48
const WHISTLE_LAND := .68
const WHISTLE_SHARE := .34


static func pressures(progress: float) -> Vector2:
	return Vector2(1.-smoothstep(.59,1.,progress),smoothstep(.0,.41,progress))


# Analytic response to the load pulse sin²(pi*t/d) switched on at t=0.
# y''+2*zeta*w*y'+w²*y=w²*sin²(pi*t/d), zero initial displacement and speed.
# Subtract a copy delayed by one period to leave a free decay after release.
static func _step(t: float, drive: float, frequency: float) -> float:
	if t<=.0:
		return .0
	var w2 := frequency*frequency
	var drag := DAMPING*frequency
	var wd := sqrt(w2-drag*drag)
	var a := w2-drive*drive
	var b := 2.*drag*drive
	var scale := -.5*w2/(a*a+b*b)
	var c := -.5-scale*a
	var s := (drag*c-scale*b*drive)/wd
	return .5+scale*(a*cos(drive*t)+b*sin(drive*t))+exp(-drag*t)*(c*cos(wd*t)+s*sin(wd*t))


static func _pulse(t: float, duration: float, frequency: float) -> float:
	var drive := TAU/duration
	return _step(t,drive,frequency)-_step(t-duration,drive,frequency)


## x, y = donor and recipient fractions of support, z = drop in metres
## (positive down), w = angular yield in radians toward the receiving grip.
static func sample(t: float, start: float, duration: float, mass: float, quiet := false) -> Vector4:
	var dt := t-start
	var d := maxf(duration,.04)
	if dt<=.0:
		return Vector4(1.,.0,.0,.0)
	if dt>=d+DECAY:
		return Vector4(.0,1.,.0,.0)
	var take := smoothstep(.18,.82,dt/d)
	if quiet or mass<=.0:
		return Vector4(1.-take,take,.0,.0)
	# Wrist and prop move together. Heavier loads recruit a stiffer arm.
	var k := STIFFNESS+345.*mass
	var frequency := sqrt(k/(.24+mass))
	var sag := 9.81*mass/k
	var fade := 1.-smoothstep(d+.31,d+DECAY,dt)
	var drop := sag*_pulse(dt,d,frequency)
	var tilt := atan2(sag,.23)*_pulse(dt-.022,d,frequency*.84)
	return Vector4(1.-take,take,drop*fade,tilt*fade)


## Recover the normalized time of an authored smoothstep(0, 1, t).
static func time_at(value: float) -> float:
	return .5-sin(asin(1.-2.*clampf(value,.0,1.))/3.)


static func whistle(t: float, still: bool) -> Vector4:
	var clock := WHISTLE_LAND+WHISTLE_SHARE if still and t>=.0 else t
	return sample(clock,WHISTLE_LAND,WHISTLE_SHARE,.11,still)
