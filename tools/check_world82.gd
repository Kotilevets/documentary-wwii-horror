extends Node
## Run the scene in a clean profile. Physics visibility is measured against
## the actual stealth light scan, even for the new window projectors.
const Days := preload("res://src/rendering/bryansk_light.gd")
const Lots := preload("res://src/rendering/return80_ground_props.gd")
const Goods := preload("res://src/rendering/household82.gd")
const Quality := preload("res://src/rendering/scene_quality.gd")
const Vapour := preload("res://src/rendering/garrison_vapour.gd")
@onready var guard = $RunGuard
var passes := 0
var failures := 0


func _ready() -> void:
	if guard.first_start():
		_run.call_deferred()


func check(ok: bool, label: String) -> void:
	if ok:
		passes += 1
	else:
		print("FAIL ",label)
		failures += 1


func _terrain(stage: Node3D) -> void:
	var props := Lots.new()
	var cache := {}
	for war in [false,true]:
		props.setup(war)
		for id in ["school","cottage","house","forge","bath","granary","millhouse","dugout","hut",
				"shop","annex","wheelhouse","burnt_school","kiln","shell","bath_eaves","brickwork","chapel","cowhouse"]:
			var n := props.put(stage,id,Vector3.ZERO)
			var m := n.mesh
			var faces := m.get_faces()
			var ok := m.get_aabb().is_finite() and not faces.is_empty() and m.get_surface_count()==1
			for v in faces:
				if not v.is_finite():
					ok = false
					break
			if not war:
				cache[id] = m
			check(ok and (not war or cache[id]!=m),id)
			n.free()


func _house(stage: Node3D) -> void:
	for n in ["FamilyTowel","Household","BrokenPots","ForestShelf","TiedBedding","FirstLesson"]:
		Goods.new().place(stage,n)
		var bounds := (stage.get_node(n) as MeshInstance3D).mesh.get_aabb()
		check(bounds.is_finite() and bounds.has_volume(),n)
	var tris := (stage.get_node("Household") as MeshInstance3D).mesh.get_faces()
	# Bread, second pickup, two windows, door, hatch, clock and mirror.
	for pair in [
		[Vector3(-1.7,1.46,.25),Vector3(-1.7,.8,1.2)],
		[Vector3(-1.1,1.46,.25),Vector3(-1.1,.77,1.15)],
		[Vector3(-1.5,1.5,-3),Vector3(-1.5,1.5,-2)],
		[Vector3(-3,1.5,0),Vector3(-2,1.5,0)],
		[Vector3(1.5,1.4,-3),Vector3(1.5,1.4,-2)],
		[Vector3(-.6,.01,-.6),Vector3(1.47,.85,-2.14)],
		[Vector3(.5,1.3,1),Vector3(-.6,.05,-.6)],
		[Vector3(-1.1,1.48,1.12),Vector3(-1.4,1.75,2.24)],
		[Vector3(-1.1,1.48,1.12),Vector3(-2.15,1.37,2.23)],
	]:
		var clear := true
		for i in range(0,tris.size(),3):
			if Geometry3D.segment_intersects_triangle(pair[0],pair[1],tris[i],tris[i+1],tris[i+2])!=null:
				clear = false
				break
		check(clear,str(pair))


func _outdoors(stage: Node3D) -> void:
	var sun := DirectionalLight3D.new()
	stage.add_child(sun)
	var env := Environment.new()
	var all := [Days.VILLAGE,Days.ROAD,Days.WOODS,Days.RETURN]
	var names := ["hamlet","path78","approach79","return80"]
	for i in all.size():
		var series: Array = all[i]
		var book: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/data/"+names[i]+".json"))
		check(series.size()==book.episodes.size(),names[i])
		for n in series.size():
			var base := 0.
			for tier in 3:
				Days.outdoors(env,sun,series,n,tier)
				if tier==0:
					base = sun.light_energy
				var sky := env.sky.sky_material as ShaderMaterial
				var axis: Vector3 = sky.get_shader_parameter("axis")
				check(axis.is_equal_approx(sun.global_basis.z.normalized()) and axis.y>0. and
					is_equal_approx(base,sun.light_energy) and base>0. and env.ambient_light_energy>0. and
					sun.shadow_enabled==(tier>0) and env.fog_density>0.,names[i]+" "+str(n))
	sun.free()


func _windows() -> void:
	var old := GameState.settings.duplicate(true)
	GameState.settings.scenery = true
	GameState.settings.graphics_quality = 1
	for act in 3:
		var parent := Node3D.new()
		parent.scene_file_path = GameState.ACTS[act].scene
		add_child(parent)
		var moon := DirectionalLight3D.new()
		moon.name = "Moon"
		parent.add_child(moon)
		var world := Quality.new()
		world.environment = Environment.new()
		parent.add_child(world)
		Stealth._scan_lights()
		check(world._windows.size()==[2,0,1][act],"openings "+str(act))
		for fixture: Light3D in world.get_children():
			check(fixture.has_meta("visual_bounce") and fixture not in Stealth._lights,"unreported "+fixture.name)
		GameState.settings.graphics_quality = 0
		world._refresh()
		for spot in world._windows:
			check(not spot.visible,"low tier")
		GameState.settings.graphics_quality = 1
		parent.free()
	Stealth._scan_lights()
	GameState.settings = old


func _run() -> void:
	guard.begin("World82")
	var stage := Node3D.new()
	add_child(stage)
	_terrain(stage)
	_house(stage)
	_outdoors(stage)
	for kind in Vapour.Kind.values():
		var plume := Vapour.new(kind,2.4)
		stage.add_child(plume)
		var batch := plume.multimesh
		var initial := batch.buffer
		var phase: Variant = plume.cloth.get_shader_parameter("time")
		plume.pose(0.)
		# The headless dummy renderer returns an empty GPU buffer, even
		# after set_instance_transform. The phase is available on both.
		var ready := phase!=null and is_equal_approx(float(phase),.32*2.4)
		if DisplayServer.get_name()!="headless":
			ready = ready and not initial.is_empty() and initial==batch.buffer
		check(ready,"first frame of vapour "+str(kind))
	_windows()
	stage.free()
	guard.end("World82")
	guard.finish(passes,failures)
