class_name PanicLook
extends RefCounted
## What panic does to the frame, as numbers, apart from the shaders
## (plan item 5). Defaults leave the picture as it was: breath 0, red gain 1,
## teal saturation unchanged, a figure looked at straight is not pushed further.

const BREATH_RADIUS := 0.03
const RED_GAIN := 0.22
const TEAL_DULL := 0.45
const TEAL_FLOOR := 0.55
const EDGE_MAX := 0.28
const DARK_CAP := 0.92


## -1..1 while he breathes; 0 while he holds, in «без вспышек», or with
## «Меньше движения кадра». The shader adds this times BREATH_RADIUS to the
## vignette radius, inside the pulse's own cap.
static func breath_amount(phase: float, holding: bool, motion: float, no_flash: bool) -> float:
	if holding or no_flash or motion <= 0.0:
		return 0.0
	return sin(phase) * clampf(motion, 0.0, 1.0)


## How much a red accent deepens. 1 at calm.
static func red_gain(panic: float) -> float:
	return 1.0 + RED_GAIN * clampf(panic, 0.0, 1.0)


## Blue-green saturation. At calm it is `base`. It never falls below
## base * TEAL_FLOOR. `strong` (0..1) is «Сильнее выделять предметы» and
## holds the color up.
static func teal_saturation(panic: float, base: float, strong: float) -> float:
	var dull := clampf(panic, 0.0, 1.0) * (1.0 - 0.65 * clampf(strong, 0.0, 1.0))
	return maxf(base * (1.0 - TEAL_DULL * dull), base * TEAL_FLOOR)


## Edge distortion of an enemy. 1 when looked at straight, or when the act
## draws enemies without a distortion floor (Act III, the interrogation).
static func periphery(angle_rad: float, distortion_floor: float) -> float:
	if distortion_floor <= 0.0:
		return 1.0
	var t := clampf((angle_rad - deg_to_rad(12.0)) / deg_to_rad(38.0), 0.0, 1.0)
	return 1.0 + EDGE_MAX * t


## Tunnel + lack of air + the breath of the frame, capped so the three
## together cannot black the picture out.
static func extra_dark(panic: float, air: float, breath: float) -> float:
	var tunnel := clampf(panic, 0.0, 1.0) * 0.32
	var air_d := (1.0 - clampf(air, 0.0, 1.0)) * 0.8
	var breath_d := absf(breath) * BREATH_RADIUS
	return minf(tunnel + air_d + breath_d, DARK_CAP)
