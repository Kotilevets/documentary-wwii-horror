extends Control
## A contact sheet. Hit coordinates and corner marks are both derived from
## the printed image, including the viewport's letterbox transform.
const OLD := preload("res://assets/textures/ui/camp_print.png")
const MEADOW := preload("res://assets/textures/ui/reunion_meadow.png")
const NEW := preload("res://assets/textures/ui/reunion_print.png")
const RECT := Rect2(96,93,1152,768)
const NEXT := 6
const INK := Color("fbf3e4")
const GOLD := Color("efc58a")
const PALE := Color("cfc6b7")
const X := 1328.
const WIDTH := 508.
const STOCK := """
shader_type canvas_item;
void fragment(){
	vec2 size=vec2(1196.,812.);
	vec2 mm=min(UV,vec2(1.)-UV)*size;
	float d=min(mm.x,mm.y);
	float edge=1.77*cos(UV.x*530.)+1.84*cos(UV.y*364.);
	float seed=fract(52.982*fract(dot(floor(UV*size),vec2(.06711,.00583))))-.5;
	float wear=.92+.044*seed+.07*smoothstep(1.,9.,d);
	vec3 ivory=vec3(.983,.921,.81)*wear;
	COLOR=vec4(ivory,smoothstep(.57,1.67,d+edge-2.6));
}"""
var cursor := 0
var active := -1
var visited: Array[int] = []
var last_print := false
var labels: Array[Label] = []
var spots: Array[Rect2] = []
var _text: Dictionary
var _head: Label
var _title: Label
var _description: Label
var _next: Label
var _photo := TextureRect.new()


func _label(at: Vector2, height: float, px: int, color: Color) -> Label:
	var item := MenuStyle.label("",px,color)
	item.position = at
	item.size = Vector2(WIDTH,height)
	item.mouse_filter = MOUSE_FILTER_IGNORE
	item.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(item)
	return item


func prepare(words: Dictionary) -> void:
	_text = words
	size = Vector2(1920,1080)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var paper := ColorRect.new()
	paper.position = RECT.position-Vector2(22,22)
	paper.size = RECT.size+Vector2(44,44)
	paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var stock := ShaderMaterial.new()
	stock.shader = Shader.new()
	stock.shader.code = STOCK
	paper.material = stock
	add_child(paper)
	_photo.position = RECT.position
	_photo.size = RECT.size
	_photo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_photo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_photo.draw.connect(_corners)
	_photo.texture = OLD
	_photo.modulate = Color("fff7e9")
	add_child(_photo)
	_head = _label(Vector2(X,87),33,21,GOLD)
	_title = _label(Vector2(X,128),68,47,INK)
	for i in NEXT:
		var profile: Dictionary = words.people[i]
		var pos := RECT.position+Vector2(profile.center[0],profile.center[1])*RECT.size
		var extent := Vector2(168,212) if i==0 or i==4 else Vector2(151,187)
		spots.append(Rect2(pos-extent*.5,extent))
		var row := _label(Vector2(X+40,226+i*53),53,30,PALE)
		row.text = profile.title
		labels.append(row)
	_description = _label(Vector2(X,580),187,28,INK)
	_description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_description.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_description.add_theme_constant_override("line_spacing",5)
	_next = _label(Vector2(X+40,790),63,30,GOLD)
	_next.text = words.leave_print
	refresh()
	hide()


func point(pos: Vector2) -> int:
	if last_print:
		return -1
	for i in NEXT:
		if spots[i].grow(9.).has_point(pos) or Rect2(X-8.,226.+53.*i,WIDTH,53.).has_point(pos):
			return i
	return NEXT if Rect2(X-8.,787,WIDTH,70.).has_point(pos) else -1


func select(index: int) -> void:
	if index>=0 and index<=NEXT and cursor!=index:
		cursor = index
		refresh()


func open_person(index: int) -> void:
	cursor = index
	active = index
	if not visited.has(index):
		visited.append(index)
	refresh()


func next_unheard() -> void:
	if cursor!=active:
		return
	for offset in range(1,NEXT+1):
		var id := (cursor+offset)%NEXT
		if not visited.has(id):
			select(id)
			return
	select(NEXT)


func show_new(plot: int) -> void:
	last_print = true
	_photo.texture = MEADOW if plot==1 else NEW
	_photo.modulate = Color.WHITE
	for row in labels:
		row.hide()
	_next.hide()
	_description.position.y = 282
	_description.size.y = 416
	_description.text = _text.after
	_head.text = _text.now
	_title.text = _text.new_title
	queue_redraw()
	_photo.queue_redraw()
	show()


func refresh() -> void:
	_head.text = str(_text.then)+"     /     "+str(visited.size())+" "+str(_text.of)+" 6"
	_title.text = _text.old_title
	var index := cursor if cursor<NEXT else active
	_description.text = _text.people[index].story if visited.has(index) else _text.tip
	for i in NEXT:
		labels[i].add_theme_color_override("font_color",GOLD if cursor==i else INK if active==i else PALE)
	_next.add_theme_color_override("font_color",GOLD if cursor==NEXT else PALE)
	queue_redraw()
	_photo.queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(0,0,1920,1080),Color(.038,.031,.023,.87))
	draw_rect(Rect2(RECT.position+Vector2(4,11),RECT.size).grow(21.),Color(.0,.0,.0,.28))
	draw_line(Vector2(X,212),Vector2(X+WIDTH,212),Color(GOLD,.47),1.)
	if last_print:
		return
	for i in NEXT:
		var p := Vector2(X+10,252+i*53)
		draw_circle(p,7.,GOLD if visited.has(i) else Color(PALE,.62),visited.has(i),-1. if visited.has(i) else 1.6,true)
	var y := 821. if cursor==NEXT else 252.+cursor*53.
	draw_line(Vector2(X-9,y-16),Vector2(X-9,y+16),GOLD,3.,true)
	draw_line(Vector2(X,563),Vector2(X+WIDTH,563),Color(GOLD,.31),1.)
	draw_line(Vector2(X,775),Vector2(X+WIDTH,775),Color(GOLD,.31),1.)
	draw_line(Vector2(X+1,821),Vector2(X+19,821),GOLD,2.,true)
	draw_polyline(PackedVector2Array([Vector2(X+12,814),Vector2(X+20,821),Vector2(X+12,828)]),GOLD,2.,true)


func _corners() -> void:
	if last_print or cursor==NEXT:
		return
	var box := spots[cursor]
	for ix in [-1,1]:
		for iy in [-1,1]:
			var p := box.get_center()-RECT.position+box.size*.50*Vector2(ix,iy)
			var points := PackedVector2Array([p-Vector2(ix*23.,0.),p,p-Vector2(0.,iy*23.)])
			_photo.draw_polyline(points,Color(.09,.06,.02,.72),6.,true)
			_photo.draw_polyline(points,Color("ffe2aa"),3.,true)
