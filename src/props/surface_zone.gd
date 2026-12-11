class_name SurfaceZone
extends Area3D
## A patch of ground that sounds different (plan item 4). Not placed in the
## acts: the ground and the boards already there keep their old loudness.
## `radius` is metres around this node. A point in two zones uses the first
## one found.

@export var surface_id: String = "ground"
@export var radius: float = 2.0


func _ready() -> void:
	add_to_group("surfaces")


func covers(point: Vector3) -> bool:
	return global_position.distance_to(point) <= radius
