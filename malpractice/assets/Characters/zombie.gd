extends CharacterBody2D

@export var speed: float = 130.0
@export var accel: float = 10.0
@export var max_health: int = 50
@export var damage: int = 15
@export var knockback_force: float = 260.0
@export var knockback_friction: float = 14.0
@export var stopping_distance: float = 14.0

@onready var detection_area: Area2D = $DetectionArea
@onready var hitbox_area: Area2D = $HitboxArea
@onready var attack_timer: Timer = $AttackCooldown
@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D

var gravity: float = ProjectSettings.get_setting("physics/2d/default_gravity")
var health: int
var player: Node2D = null
var can_attack: bool = true
var knockback_velocity: Vector2 = Vector2.ZERO
var is_attacking: bool = false


func _ready() -> void:
	health = max_health
	add_to_group("enemy")
	detection_area.body_entered.connect(_on_detection_area_body_entered)
	detection_area.body_exited.connect(_on_detection_area_body_exited)
	hitbox_area.body_entered.connect(_on_hitbox_area_body_entered)
	attack_timer.timeout.connect(_on_attack_timer_timeout)
	sprite.animation_finished.connect(_on_animation_finished)


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y += gravity * delta

	var desired_vx: float = 0.0

	if player != null and is_instance_valid(player):
		var dx: float = player.global_position.x - global_position.x
		if abs(dx) > stopping_distance:
			desired_vx = sign(dx) * speed

	velocity.x = lerp(velocity.x, desired_vx, accel * delta) + knockback_velocity.x
	velocity.y += knockback_velocity.y
	knockback_velocity = knockback_velocity.lerp(Vector2.ZERO, knockback_friction * delta)

	move_and_slide()
	if not is_attacking:
		if desired_vx != 0.0:
			sprite.flip_h = desired_vx < 0.0
			sprite.play("Walk")
		else:
			sprite.play("Eating")

	if can_attack and player != null and hitbox_area.overlaps_body(player):
		_deal_damage(player)


func take_damage(amount: int, knockback: Vector2 = Vector2.ZERO) -> void:
	if health <= 0:
		return

	health = max(health - amount, 0)
	knockback_velocity = knockback
	_hit_flash()

	if health <= 0:
		queue_free()


func _hit_flash() -> void:
	modulate = Color(2.0, 2.0, 2.0)
	await get_tree().create_timer(0.1).timeout
	if is_instance_valid(self):
		modulate = Color.WHITE


func _deal_damage(target: Node2D) -> void:
	if not can_attack or not is_instance_valid(target):
		return

	can_attack = false
	attack_timer.start()
	is_attacking = true
	sprite.play("Attack1")

	if target.has_method("take_damage"):
		var push_dir: Vector2 = (target.global_position - global_position).normalized()
		push_dir.y = min(push_dir.y, -0.25)
		target.take_damage(damage, push_dir.normalized() * knockback_force)


func _on_detection_area_body_entered(body: Node2D) -> void:
	print("detected: ", body.name, " groups: ", body.get_groups())
	if body.is_in_group("player"):
		player = body


func _on_detection_area_body_exited(body: Node2D) -> void:
	if body == player:
		player = null


func _on_hitbox_area_body_entered(body: Node2D) -> void:
	if body.is_in_group("player") and can_attack:
		_deal_damage(body)


func _on_attack_timer_timeout() -> void:
	can_attack = true

func _on_animation_finished() -> void:
	if sprite.animation == "Attack1":
		is_attacking = false
