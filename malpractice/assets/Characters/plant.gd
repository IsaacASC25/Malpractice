extends CharacterBody2D

@export_group("Stats")
@export var speed: float = 130.0
@export var accel: float = 10.0
@export var max_health: int = 50
@export var damage: int = 15
@export var knockback_force: float = 260.0
@export var stopping_distance: float = 14.0

@export_group("Animations (must match SpriteFrames exactly)")
@export var anim_walk: String = "walk"
@export var anim_idle: String = "idle"
@export var anim_attack: String = "attack"
@export var anim_death: String = "dead"
@export var sprite_faces_right: bool = true

@export_group("Health Bar")
@export var health_bar_offset: Vector2 = Vector2(70, -100)

@onready var detection_area: Area2D = $DetectionArea
@onready var hitbox_area: Area2D = $HitboxArea
@onready var attack_timer: Timer = $AttackCooldown
@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D

var gravity: float = ProjectSettings.get_setting("physics/2d/default_gravity")
var health: int
var health_bar: HealthBar
var player: Node2D = null
var can_attack: bool = true
var is_attacking: bool = false
var is_dead: bool = false


func _ready() -> void:
	health = max_health
	add_to_group("enemy")

	health_bar = HealthBar.new()
	health_bar.offset = health_bar_offset
	add_child(health_bar)
	health_bar.set_health(health, max_health)

	detection_area.body_entered.connect(_on_detection_area_body_entered)
	detection_area.body_exited.connect(_on_detection_area_body_exited)
	hitbox_area.body_entered.connect(_on_hitbox_area_body_entered)
	attack_timer.timeout.connect(_on_attack_timer_timeout)
	sprite.animation_finished.connect(_on_animation_finished)

	for a in [anim_walk, anim_idle, anim_attack, anim_death]:
		if not sprite.sprite_frames.has_animation(a):
			push_warning("%s is missing animation: %s" % [name, a])
	if sprite.sprite_frames.has_animation(anim_attack):
		sprite.sprite_frames.set_animation_loop(anim_attack, false)


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y += gravity * delta

	if is_dead:
		velocity.x = move_toward(velocity.x, 0.0, 800.0 * delta)
		move_and_slide()
		return

	var desired_vx: float = 0.0
	if player != null and is_instance_valid(player):
		var dx: float = player.global_position.x - global_position.x
		if abs(dx) > stopping_distance:
			desired_vx = sign(dx) * speed

	velocity.x = lerp(velocity.x, desired_vx, accel * delta)
	move_and_slide()

	if not is_attacking:
		if desired_vx != 0.0:
			sprite.flip_h = (desired_vx < 0.0) if sprite_faces_right else (desired_vx > 0.0)
			_play(anim_walk)
		else:
			_play(anim_idle)

	if can_attack and player != null and hitbox_area.overlaps_body(player):
		_deal_damage(player)


func take_damage(amount: int, knockback: Vector2 = Vector2.ZERO) -> void:
	if is_dead:
		return

	health = maxi(health - amount, 0)
	health_bar.set_health(health, max_health)

	if health <= 0:
		_die()
	else:
		velocity = knockback
		_hit_flash()


func _die() -> void:
	is_dead = true
	can_attack = false
	is_attacking = false
	player = null

	set_deferred("collision_layer", 0)
	detection_area.set_deferred("monitoring", false)
	hitbox_area.set_deferred("monitoring", false)

	if sprite.sprite_frames.has_animation(anim_death):
		sprite.sprite_frames.set_animation_loop(anim_death, false)
		sprite.play(anim_death)

		var waited := 0.0
		while sprite.is_playing() and waited < 3.0:
			await get_tree().process_frame
			waited += get_process_delta_time()

	queue_free()


func _deal_damage(target: Node2D) -> void:
	if is_dead or not can_attack or not is_instance_valid(target):
		return

	can_attack = false
	attack_timer.start()

	if sprite.sprite_frames.has_animation(anim_attack):
		is_attacking = true
		sprite.play(anim_attack)

	if target.has_method("take_damage"):
		var push_dir: Vector2 = (target.global_position - global_position).normalized()
		push_dir.y = minf(push_dir.y, -0.25)
		target.take_damage(damage, push_dir.normalized() * knockback_force)


func _play(anim: String) -> void:
	if not sprite.sprite_frames.has_animation(anim):
		return
	if sprite.animation != anim or not sprite.is_playing():
		sprite.play(anim)


func _hit_flash() -> void:
	modulate = Color(2.0, 2.0, 2.0)
	await get_tree().create_timer(0.1).timeout
	if is_instance_valid(self):
		modulate = Color.WHITE


func _on_detection_area_body_entered(body: Node2D) -> void:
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
	if sprite.animation == anim_attack:
		is_attacking = false
