class_name HealthBar
extends Node2D

@export var bar_size: Vector2 = Vector2(40, 5)
@export var offset: Vector2 = Vector2(-20, -50)
@export var back_color: Color = Color(0.1, 0.1, 0.1, 0.8)
@export var fill_color: Color = Color(0.2, 0.9, 0.2)
@export var low_color: Color = Color(0.9, 0.2, 0.2)

var current: int = 1
var maximum: int = 1


func set_health(cur: int, max_hp: int) -> void:
	current = cur
	maximum = maxi(max_hp, 1)
	queue_redraw()


func _draw() -> void:
	var ratio := clampf(float(current) / float(maximum), 0.0, 1.0)
	draw_rect(Rect2(offset, bar_size), back_color)
	var color := fill_color if ratio > 0.3 else low_color
	draw_rect(Rect2(offset, Vector2(bar_size.x * ratio, bar_size.y)), color)
