extends Node
## Exercise the same binding used in-game. Check both halves of each
## packed chart separately so recolouring a single normal map cannot pass.
const Portrait := preload("res://src/rendering/portrait.gd")
const Charts := Portrait.Chart95
const Roster := preload("res://src/rendering/patrol_roster.gd")
@onready var guard = $RunGuard
var passed := 0
var failed := 0
var colours := {}
var surfaces := {}
var visited := {}


func _ready() -> void:
	if guard.first_start():
		_run.call_deferred()


func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ",label)
	passed += int(ok)
	failed += int(not ok)


func _sample(mat: ShaderMaterial, name95: String) -> void:
	var chart: Texture2D = mat.get_shader_parameter("face_chart95")
	if chart==null or chart.resource_path!=Charts.ROOT+name95+".png":
		check(false,"incorrect role "+name95)
		return
	var img := chart.get_image()
	var n := chart.get_height()
	var layout: Vector2 = mat.get_shader_parameter("face_layout95")
	var shape := chart.get_width()==2*n and n>=448 and layout.x==n and img.has_mipmaps()
	var colour := PackedByteArray()
	var surface := PackedByteArray()
	var min_r := 1.
	var max_r := .0
	for i in 16:
		for j in 16:
			var u := roundi(n*(.19+.04*i))
			var v := roundi(n*(.18+.04*j))
			var px := img.get_pixel(u+n,v)
			min_r = minf(min_r,px.b)
			max_r = maxf(max_r,px.b)
			colour.append_array(PackedByteArray([img.get_pixel(u,v).r8,img.get_pixel(u,v).g8]))
			surface.append_array(PackedByteArray([px.r8,px.g8]))
	var a := colour.hex_encode()
	var b := surface.hex_encode()
	var unique := not colours.has(a) and not surfaces.has(b)
	check(shape and unique and min_r>=.38 and max_r<=.85 and max_r-min_r>.12,
			"distinct colour, relief and roughness "+name95)
	colours[a] = name95
	surfaces[b] = name95
	visited[name95] = true


func _run() -> void:
	guard.begin("Faces95")
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://src/rendering/shaders/enemy_body.gdshader")
	for index in Portrait.Cast.size():
		Portrait.bind_skin(mat,index)
		_sample(mat,"cast_"+str(Portrait.Cast.keys()[index]).to_lower())
	for pair in [["kolya",Portrait.Cast.YOUTH,Portrait.Cast.MILLER],
			["lida",Portrait.Cast.GIRL,Portrait.Cast.ELDER],
			["lida_brother",Portrait.Cast.BOY,Portrait.Cast.NEIGHBOUR]]:
		Portrait.bind_skin(mat,pair[1],pair[0])
		_sample(mat,pair[0])
		var earlier: Texture2D = mat.get_shader_parameter("face_chart95")
		Portrait.bind_skin(mat,pair[2],pair[0])
		_sample(mat,pair[0]+"_later")
		Portrait.bind_skin(mat,pair[1],pair[0])
		check(mat.get_shader_parameter("face_chart95")==earlier,"age reversal "+str(pair[0]))
	Portrait.bind_skin(mat,Portrait.Cast.SOLDIER)
	var roles := ["lida_mother","grandson","courier","commander","pavel","camp_cook","camp_nurse",
			"camp_radio","gatehouse_neighbor","refuge_mother","refuge_daughter","home_neighbor",
			"investigator","brother/1","brother/3","lane_guard/0","lane_guard/1"]
	roles.append_array(Portrait.Likeness.SECONDARY.values())
	for i in 10:
		roles.append("village/"+str(i))
		roles.append("column/"+str(i))
	for id in Roster.CAST:
		roles.append("patrol/"+str(id))
	for id in ["depot_clerk","depot_driver","depot_operator","dispatch_runner","dispatch_officer",
			"gate_driver","mess_cook","loaders/0","loaders/1","queue/1","queue/2","supply/0",
			"supply/1","relief/0","relief/1","mill_porter"]:
		roles.append("patrol/"+id)
	var lanes := {"way":{4:1,5:1,7:2,8:2,9:2},"road":{2:1,4:1,5:2,6:1},
			"approach":{2:1,4:1,5:1,6:2,7:2}}
	for book in lanes:
		for leg in lanes[book]:
			for i in lanes[book][leg]:
				roles.append("lane_guard/%s/%d/%d"%[book,leg,i])
	for role in roles:
		Portrait.individualise94(mat,role)
		_sample(mat,role.replace("/","_"))
	check(visited.size()==117,"all 117 profiles were exercised")
	guard.end("Faces95")
	guard.finish(passed,failed)
