extends Node3D
## Exercise staged and street timing independently of rendering and FPS.
const Blink := preload("res://src/rendering/blink100.gd")
const Father := preload("res://src/rendering/fishing_father.gd")
const Pair := preload("res://src/rendering/lida_family.gd")
@onready var guard = $RunGuard
var passed := 0
var failed := 0


func _ready() -> void:
	if guard.first_start(): _run.call_deferred()


func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ",label)
	passed += int(ok)
	failed += int(not ok)


func _timing(phase: float) -> void:
	var safe := true
	var peak := .0
	var last := .0
	var contacts := 0
	var earliest := 100
	var longest := 0
	var previous := 0
	for i in 1800:
		var t := i/30.
		var lid := Blink.sample(t,phase,3.8,1.3)
		safe = safe and lid>=.0 and lid<=1.
		peak = maxf(peak,absf(lid-last))
		if lid==1. and last<1.:
			if contacts>0:
				earliest = mini(earliest,i-previous)
				longest = maxi(longest,i-previous)
			contacts += 1
			previous = i
		last = lid
	check(safe and peak<.81,"bounded travel at 30 fps")
	check(contacts>=15 and contacts<=16,"every full blink reaches contact at 30 fps")
	check(longest-earliest>16,"individual intervals vary")
	check(Blink.pulse(-.055,phase)<Blink.pulse(.055,phase),"short descent, longer return")


func _cast() -> void:
	var dad := Father.new()
	add_child(dad)
	dad.build(2)
	for t in [.671,1.15,.671]:
		dad.sample(t,.0,.1,.0,1.,false)
		check(dad._skin.get_shader_parameter("blink")==float(t<1.),"father returns to same frame on seek")
	dad.free()
	var family := Pair.new()
	add_child(family)
	family.build(2)
	for t in [.92,2.4]:
		for face in [family._lida,family._boy]:
			face.attend(t,Vector3(0,1,2),Vector3(1,1,2),.1,.98,.0)
		check(family._lida._skin.get_shader_parameter("blink")==float(t<1.) and
				family._boy._skin.get_shader_parameter("blink")==float(t>1.),"mother and child have separate cues")
	family.free()


func _run() -> void:
	guard.begin("Blink100")
	for phase in [.47,1.24,2.4,3.7]:
		_timing(phase)
	_cast()
	guard.end("Blink100")
	guard.finish(passed,failed)
