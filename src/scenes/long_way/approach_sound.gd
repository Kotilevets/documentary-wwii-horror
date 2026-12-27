extends Node3D
## Trigger on approach, in world space. Once placed, a sound stays where it
## started even if the listener turns. Menus freeze both the cue and its tail.
const EVENTS := {
	2:[18., ["cloth_tear_01","За пологом рвётся ткань",.0,1.,-5.,-15.]],
	16:[20.,["step_boot_board_01","За спиной скрипнула доска",.0,0.,3.,-4.],
		["step_boot_board_01","Ещё один шаг",.87,.7,4.2,-5.],
		["breath_catch_01","Коля затаил дыхание",1.32,0.,.45,-11.]],
	21:[27.,["step_boot_01","Тяжёлый шаг слева",.0,-4.,.7,-4.],
		["step_boot_01","Шаги прекратились",.55,-3.8,1.6,-6.]],
	33:[21.,["door_creak_01","Скрип двери впереди",.0,.6,-6.,-6.]],
	52:[22.,["step_boot_board_01","Доски прогнулись слева",.0,-4.,-1.8,-6.],
		["step_player_board_01","Лёгкие шаги справа",1.1,4.,-.4,-7.]],
	60:[29.,["cloth_tear_01","Бумага рвётся на ветру",.0,-2.,-4.,-10.]],
	63:[35.,["step_boot_board_01","Шаги справа от класса",.0,6.,-4.,-4.],
		["step_boot_board_01","Ближе к двери",.67,4.,-4.,-5.],
		["door_knock_01","Стук в дверь",1.41,2.5,-5.,-7.]],
	76:[28.,["door_hit_01","Удар в дверь позади",.0,-3.,6.,-9.]],
	82:[21.,["hinge_snap","Ветка зацепилась за кору",.0,1.,-6.,-12.]]
}
var armed := {}
var pending: Array = []
var elapsed := 0.
var origin: Transform3D
var voices: Array[AudioStreamPlayer3D] = []


func _ready() -> void:
	for i in 3:
		var source := AudioStreamPlayer3D.new()
		source.max_distance = 27.
		source.unit_size = 4.
		add_child(source)
		voices.append(source)


func tick(h,dt: float) -> void:
	var walking: bool = h.mode=="field"
	for p in voices:
		if p.stream!=null and p.stream_paused==walking:
			p.stream_paused = not walking
	if not walking or h.state.get("done",false):
		return
	var key: int = 10*h.state.leg+h.state.step
	if key!=armed.get("key",-1):
		pending.clear()
		armed = {"key":key}
		for source in voices:
			source.stop()
	if not EVENTS.has(key):
		return
	if not armed.has("started"):
		if h.dist()>float(EVENTS[key][0]):
			return
		armed.started = true
		pending = EVENTS[key].slice(1)
		origin = h.body.global_transform
		elapsed = 0.
	elapsed += dt
	if pending.is_empty() or elapsed<float(pending[0][2]):
		return
	var entry: Array = pending.pop_front()
	var voice := voices[pending.size()]
	voice.global_position = origin*Vector3(entry[3],1.16,entry[4])
	voice.stream = load("res://assets/audio/sfx/"+entry[0]+".ogg")
	voice.volume_db = entry[5]+linear_to_db(GameState.world_volume())
	voice.play()
	if GameState.flag("sound_captions"):
		h._note("[ "+entry[1]+" ]",2.3)
