class_name WireGap
extends Interactable
## A gap under barbed wire (docs/ARCHITECTURE.md, "Рана и бинт"): someone
## has dug out the earth and propped the lowest strand on a forked stick -
## the stick is the blue-green thing to use. The boy crawls through on his
## belly, from whichever side he is on to the other. The gap is narrow: the
## barbs always catch his forearm (Wound.cut) - the price of a way past
## the eyes on the road.
##   Crawling is heard (an action noise, half as loud crouched - then it is
## slower too); he cannot look about or stop halfway. Caught meanwhile, the
## crawl is cut short.
##   The wire runs along local X; one crosses along local Z, from -Z to +Z
## or back. The wire itself (posts, strands, the invisible wall) is the
## level's: this is only the gap.

signal crawled(player: Node)

## How far from the wire line he lies down and gets up, metres.
const REACH := 0.75
## Eye height lying on the ground.
const CRAWL_EYE := 0.3
## Seconds to get down and to get up.
const LIE_TIME := 0.35
## Crawling noise (Stealth action noise; x Player.care()).
const CRAWL_NOISE := 0.35
## How far through the crawl the barbs catch him (0..1).
const CUT_AT := 0.55
## Depth of the box the interact ray finds, across the wire.
const BOX_DEPTH := 0.7

@export var crawl_time: float = 1.8
## Crouched (carefully) it takes this much longer.
@export var careful_factor: float = 1.6

var busy := false
var _player: Player = null
var _tween: Tween = null
var _cut_done := false


func _init() -> void:
	super()
	# Keep the texture's own light and dark values under the teal pass.
	tint_albedo = false
	# What the interact ray finds: the gap from both sides. Shallow: a ray
	# does not see a shape it starts inside, and his eye comes no closer to
	# the wire line than 0.4 m (the wire's wall and his body) - pressed to
	# the wire, crouched, or turning round where he got up, he finds it.
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.0, 0.7, BOX_DEPTH)
	shape.shape = box
	shape.position = Vector3(0.0, 0.35, 0.0)
	add_child(shape)


## Keep the layout's flat blood-drop surface and the interaction box intact.
## Only the meshes below are seen. Both get the normal interaction stencil.
static var _stick_mesh: ArrayMesh
static var _soil_mesh: ArrayMesh


func _ready() -> void:
	if _stick_mesh == null:
		_stick_mesh = _stick()
	_display("ForkedStick", _stick_mesh)
	var scrape := get_node_or_null("Scrape") as CSGBox3D
	if scrape != null:
		scrape.layers = 0
		if _soil_mesh == null:
			_soil_mesh = _earth()
		_display("DisturbedEarth", _soil_mesh)
	super()


func _display(label: String, form: ArrayMesh) -> void:
	var part := MeshInstance3D.new()
	part.name = label
	part.mesh = form
	add_child(part)


static func _surface(texture: String, tiling: Vector3) -> SurfaceTool:
	var mat := Surfaces.material(texture).duplicate() as StandardMaterial3D
	mat.uv1_scale = tiling
	mat.normal_scale = 0.68
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = Color(0.72, 0.96, 0.89)
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	mesh.set_material(mat)
	return mesh


static func _join(mesh: SurfaceTool, start: int, rows: int, cols: int, loop: bool) -> void:
	for row in rows - 1:
		for col in (cols if loop else cols - 1):
			var a := start + row * cols + col
			var b := start + row * cols + (col + 1) % cols
			mesh.add_index(a)
			mesh.add_index(b)
			mesh.add_index(a + cols)
			mesh.add_index(b)
			mesh.add_index(b + cols)
			mesh.add_index(a + cols)


## Bark ridges run up the stem and around the broken side shoot. The two
## prongs straddle the actual strand at y = 0.30, z = 0.
static func _stick() -> ArrayMesh:
	var mesh := _surface("bark", Vector3(5.5, 2.6, 5.5))
	var first := 0
	for branch in [
			[Vector4(231, 0, 3, 25), Vector4(221, 35, 2, 22), Vector4(207, 72, -4, 17),
			Vector4(203, 111, 1, 17), Vector4(194, 139, 4, 21), Vector4(190, 163, 5, 17),
			Vector4(180, 203, 5, 16), Vector4(161, 247, -2, 15), Vector4(159, 271, -2, 18),
			Vector4(150, 296, -19, 13), Vector4(147, 334, -29, 11),
			Vector4(136, 373, -32, 9), Vector4(136, 374, -32, 0.1)],
			[Vector4(163, 258, 0, 11), Vector4(164, 278, 10, 14), Vector4(177, 298, 23, 12),
			Vector4(184, 333, 35, 10), Vector4(183, 348, 36, 8), Vector4(183, 349, 36, 0.1)],
			[Vector4(195, 126, 4, 9), Vector4(205, 143, 16, 11), Vector4(221, 157, 24, 6),
			Vector4(221, 158, 24, 0.1)]]:
		for p: Vector4 in branch:
			for j in 18:
				var angle := TAU * j / 18.0
				var ridge := sin(7.0 * angle + p.y * 0.007) + 0.5 * cos(3.0 * angle)
				var r := p.w * (1.0 + 0.075 * ridge)
				var light := 0.73 + 0.18 * ridge if p.w > 1.0 else 1.0
				mesh.set_color(Color(light, light, light))
				mesh.add_vertex(Vector3(p.x + r * cos(angle), p.y + 1.5 * ridge, p.z + r * sin(angle)) * 0.001)
		_join(mesh, first, branch.size(), 18, true)
		first += branch.size() * 18
	mesh.generate_normals()
	return mesh.commit()


## Two old palm prints in the scraped earth, fingers trailing forward.
static func _print_at(x: float, z: float, side: float) -> float:
	var along := z + side * 0.155 + 0.10
	var across := x + side * (0.108 + 0.11 * along)
	if absf(across) > 0.082 or along < -0.136 or along > 0.058:
		return 0.0
	var palm := 1.0 - smoothstep(0.45, 1.1, Vector2(across / 0.044, along / 0.055).length())
	var thumb := 1.0 - smoothstep(0.35, 1.0, Vector2((across - side * 0.045) / 0.015,
			(along + 0.031) / 0.041).length())
	var marks := maxf(palm, thumb)
	for i in 4:
		var line := (i - 1.5) * (0.016 - 0.053 * along)
		var end := -0.104 + 0.010 * absf(1.0 - i * 0.85)
		var groove := Vector2(across - line, along - clampf(along, end, -0.033))
		marks = maxf(marks, 1.0 - smoothstep(0.004, 0.012, groove.length()))
	return marks


static func _earth() -> ArrayMesh:
	var mesh := _surface("earth", Vector3.ONE * 1.65)
	var noise := FastNoiseLite.new()
	noise.seed = 9183
	noise.frequency = 1.0
	var cols := 111
	var rows := 161
	for row in rows:
		for col in cols:
			var x := (col - 55) * 0.01
			var z := (row - 80) * 0.01
			var soil := noise.get_noise_2d(x * 12.0, z * 12.0)
			var grit := noise.get_noise_2d(x * 58.0, z * 58.0)
			var rim := pow(absf(x / 0.44), 3.0) + pow(absf(z / 0.68), 3.0) + 0.30 * soil
			var bank := smoothstep(0.24, 0.7, rim) * (1.0 - smoothstep(0.76, 1.13, rim))
			var marks := maxf(_print_at(x, z, 1.0), _print_at(x, z, -1.0))
			var y := 0.021 + 0.003 * soil + 0.0015 * grit - 0.005 * marks
			y += bank * (0.021 + 0.025 * soil + 0.012 * grit)
			y -= 0.035 * smoothstep(0.80, 1.15, rim)
			var value := clampf(0.78 + 0.28 * soil + 0.17 * grit - 0.48 * marks, 0.12, 1.0)
			mesh.set_color(Color(value, value, value))
			mesh.add_vertex(Vector3(x, y, z))
	_join(mesh, 0, rows, cols, false)
	mesh.generate_normals()
	return mesh.commit()


func can_interact(player: Node) -> bool:
	var p := player as Player
	return not busy and p != null and not p.seized and not p.is_hidden and not p.is_seated


func interact(player: Node) -> void:
	if not can_interact(player):
		return
	super(player)
	_crawl(player as Player)


## Where he lies down (`side` -1: the -Z side, 1: the +Z side).
func side_point(side: float) -> Vector3:
	return global_transform * Vector3(0.0, 0.0, REACH * signf(side))


## The side of the wire `at` is on: -1 or 1.
func side_of(at: Vector3) -> float:
	return -1.0 if (global_transform.affine_inverse() * at).z < 0.0 else 1.0


func _crawl(p: Player) -> void:
	busy = true
	_player = p
	_cut_done = false
	var from_side := side_of(p.global_position)
	var a := side_point(from_side)
	var b := side_point(-from_side)
	var careful := p.care() < 1.0
	var t := crawl_time * (careful_factor if careful else 1.0)
	if p.satchel.is_open:
		p.satchel.close()
	p.crawling = true
	p.velocity = Vector3.ZERO
	p.collision.disabled = true
	p.look_towards(b + Vector3.UP * 0.25)
	Sfx.play_at("wire_scrape", global_position + Vector3.UP * 0.3, 0.6 if careful else 1.0)
	Stealth.emit_action_noise(global_position, CRAWL_NOISE * p.care(), p)
	_tween = create_tween()
	_tween.tween_property(p, "global_position", a, LIE_TIME * 0.6)
	_tween.parallel().tween_property(p.head, "position:y", CRAWL_EYE, LIE_TIME)
	_tween.tween_method(_crawl_step.bind(a, b), 0.0, 1.0, t)
	_tween.tween_property(p.head, "position:y", Player.CROUCH_EYE, LIE_TIME)
	_tween.tween_callback(_finish)


func _crawl_step(k: float, a: Vector3, b: Vector3) -> void:
	if _player == null:
		return
	if _player.seized:
		_abort()
		return
	_player.global_position = a.lerp(b, k)
	if not _cut_done and k >= CUT_AT:
		_cut_done = true
		Sfx.play_at("cloth_tear", _player.global_position + Vector3.UP * 0.3, 1.0, _player)
		if _player.wound != null:
			_player.wound.cut()


func _finish() -> void:
	if _player != null:
		_player.collision.disabled = false
		_player.crawling = false
		crawled.emit(_player)
	_player = null
	_tween = null
	busy = false


## Caught under the wire: the crawl ends where it is.
func _abort() -> void:
	if _tween != null:
		_tween.kill()
	_tween = null
	if _player != null:
		_player.collision.disabled = false
		_player.crawling = false
	_player = null
	busy = false


func _process(_delta: float) -> void:
	if busy and _player != null and _player.seized:
		_abort()
