extends Node2D

# Barrier positions (world X, Y). Edit these if you need to move them.
@export var barrier_positions: Array[Vector2] = [
	Vector2(390.0, 0.0),
	Vector2(3650.0, 0.0),
	Vector2(6400.0, 0.0),
	Vector2(8000.0, 0.0),
	Vector2(9390.0, 0.0),
	Vector2(10630.0, 0.0) 
]

@export var barrier_width: float = 16.0
@export var barrier_height: float = 4000.0
@export var barrier_layer: int = 1


func _ready() -> void:
	for pos in barrier_positions:
		_create_barrier(pos)


func _create_barrier(pos: Vector2) -> void:
	var body := StaticBody2D.new()
	body.position = pos
	body.collision_layer = barrier_layer
	body.collision_mask = 0
	body.name = "Barrier_%d" % int(pos.x)

	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(barrier_width, barrier_height)
	shape.shape = rect
	body.add_child(shape)

	add_child(body)
