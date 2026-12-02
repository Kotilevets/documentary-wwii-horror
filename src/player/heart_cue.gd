class_name HeartCue
extends Node
## «Показывать удары сердца» (settings «Удобство»; docs/ARCHITECTURE.md,
## «Удобство»): for those who hear the heart badly, each beat is also seen
## and, while the breath is held, felt. On PanicSystem's beat - the one the
## breath is judged by and the heart is heard on - the frame darkens and lets
## go with the vignette's pulse (g_beat_dim, held together with the tunnel's
## pulse to PULSE_DY in film_common.gdshaderinc): its edges in the open, the
## whole view through the gaps of a hiding place (g_beat_wide). Darker, never
## lighter: light in the gaps is an enemy's torch. The catch of breath before
## a sob is a jolt of the gamepad and a small start of the view. Under light
## or dust in the gaps the beat shown gives way (GAP_FADE). Off by
## default: then nothing is set and nothing rumbles.

const HeartbeatAudio := preload("res://src/player/heartbeat_audio.gd")

## How far a beat darkens the frame at its peak, as a share of the tone (the
## shader then holds it to PULSE_DY): half of that with the heart quiet, all
## of it when it is heard at LOUD (HeartbeatAudio.heard_amp).
const DIM := 0.5
const LOUD := 0.6
## The gamepad on a beat while the breath is held, and on the catch: weak
## motor, strong motor, seconds. Short, so that 165 beats a minute stay apart.
const BEAT_RUMBLE := Vector3(0.15, 0.45, 0.08)
const CATCH_RUMBLE := Vector3(0.6, 0.8, 0.18)
## The start of the view on the catch (Player.flinch; a quarter of it with
## «Меньше движения кадра», as every start).
const CATCH_FLINCH := 0.25

## Light or dust in the gaps of a hiding place (HideOverlay) is laid over the
## frame in sRGB, and a step of the frame under it comes out larger on the
## screen than in the frame: the beat shown gives way to it, all gone at this
## much of it (the overlay's alpha is at most the torch's light plus GAP_DUST
## times the dust; docs/ARCHITECTURE.md, «Вспышки и мерцание»).
const GAP_FADE := 0.1
const GAP_DUST := 1.25

## What was last given to the shaders (tests: headless cannot read them back).
var dim := 0.0
var wide := 0.0
## Catches of breath shown so far (tests).
var catches_shown := 0

var _player: Player
var _heart: HeartbeatAudio
var _catches := 0


func _ready() -> void:
	_player = get_parent() as Player
	_heart = get_node_or_null("../Heartbeat") as HeartbeatAudio
	PanicSystem.heartbeat.connect(_on_heartbeat)


func _exit_tree() -> void:
	if dim != 0.0 or wide != 0.0:
		_push(0.0, 0.0)


func _process(_delta: float) -> void:
	var on := GameState.flag("heart_double")
	var b: BreathControl = _player.breath if _player != null else null
	if b != null and b.catches != _catches:
		_catches = b.catches
		if on:
			catches_shown += 1
			GameState.rumble(CATCH_RUMBLE.x, CATCH_RUMBLE.y, CATCH_RUMBLE.z)
			_player.flinch(CATCH_FLINCH)
	var d := 0.0
	var w := 0.0
	if on and _player != null:
		var gaps: float = _player.shown_leak() + GAP_DUST * _player.dust if _player.hide_overlay.visible else 0.0
		d = DIM * PanicSystem.beat_pulse() * loudness() * (1.0 - smoothstep(0.0, GAP_FADE, gaps))
		w = 1.0 if _player.hide_overlay.visible and _player._opened_k < 1.0 else 0.0
	if d != dim or w != wide:
		_push(d, w)


## 0.5..1: how loud the heart is heard now.
func loudness() -> float:
	var amp := _heart.heard_amp if _heart != null else LOUD
	return 0.5 + 0.5 * clampf(amp / LOUD, 0.0, 1.0)


func _on_heartbeat() -> void:
	var b: BreathControl = _player.breath if _player != null else null
	if GameState.flag("heart_double") and b != null and b.cues and b.holding:
		GameState.rumble(BEAT_RUMBLE.x, BEAT_RUMBLE.y, BEAT_RUMBLE.z)


func _push(d: float, w: float) -> void:
	dim = d
	wide = w
	RenderingServer.global_shader_parameter_set("g_beat_dim", d)
	RenderingServer.global_shader_parameter_set("g_beat_wide", w)
