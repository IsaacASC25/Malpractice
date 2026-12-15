extends CharacterBody2D

signal health_changed(current_health: int, max_health: int)
signal died

const SPEED = 240.0
const RUN_SPEED = 360.0
const CROUCH_SPEED = 120.0
const JUMP_VELOCITY = -420.0

const ATTACK_DAMAGE = 25
const ATTACK_KNOCKBACK = 280.0
const ATTACK_ACTIVE_TIME = 0.15

const ABILITY_DAMAGE = 45
const ABILITY_KNOCKBACK = 380.0
const ABILITY_COOLDOWN = 2.5

const ULTIMATE_DAMAGE = 90
const ULTIMATE_KNOCKBACK = 500.0
const ULTIMATE_COOLDOWN = 8.0

const MAX_HEALTH = 100
const INVINCIBILITY_DURATION = 0.5
const KNOCKBACK_FRICTION = 14.0

@onready var attack_area: Area2D = $AttackArea
@onready var attack_timer: Timer = $AttackCooldown
@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D

var health: int = MAX_HEALTH
var facing_dir: float = 1.0

var can_attack: bool = true
var can_use_ability: bool = true
var can_use_ultimate: bool = true

var is_action_locked: bool = false
var is_crouching: bool = false
var is_invincible: bool = false
var is_dead: bool = false
var knockback_velocity: Vector2 = Vector2.ZERO


func _ready() -> void:
	add_to_group("player")
	health_changed.emit(health, MAX_HEALTH)

	attack_area.monitoring = false
	attack_area.body_entered.connect(_on_attack_area_body_entered)
	attack_timer.timeout.connect(_on_attack_timer_timeout)


func _physics_process(delta: float) -> void:
	if is_dead:
		return

	# Add gravity
	if not is_on_floor():
		velocity += get_gravity() * delta

	# Handle crouch (only while grounded and not mid-attack/ability)
	is_crouching = Input.is_action_pressed("crouch") and is_on_floor() and not is_action_locked

	# Handle jump
	if Input.is_action_just_pressed("jump") and is_on_floor() and not is_crouching and not is_action_locked:
		velocity.y = JUMP_VELOCITY

	# Get left/right input
	var direction := Input.get_axis("move_left", "move_right")
	if direction != 0.0 and not is_action_locked:
		_set_facing(sign(direction))

	# Choose speed based on crouch / run / walk
	var move_speed := SPEED
	if is_crouching:
		move_speed = CROUCH_SPEED
	elif Input.is_action_pressed("run"):
		move_speed = RUN_SPEED

	if direction and not is_action_locked:
		velocity.x = direction * move_speed
	else:
		velocity.x = move_toward(velocity.x, 0, move_speed)

	# Apply knockback and decay it smoothly
	velocity += knockback_velocity
	knockback_velocity = knockback_velocity.lerp(Vector2.ZERO, KNOCKBACK_FRICTION * delta)

	move_and_slide()

	# Remove knockback impulse before next frame's calculation
	velocity -= knockback_velocity

	# Handle combat & special actions
	if not is_action_locked:
		if Input.is_action_just_pressed("basic attack") and can_attack:
			_perform_attack("Attack", ATTACK_DAMAGE, ATTACK_KNOCKBACK, ATTACK_ACTIVE_TIME)
		elif Input.is_action_just_pressed("ability") and can_use_ability:
			_trigger_ability()
		elif Input.is_action_just_pressed("ultimate") and can_use_ultimate:
			_trigger_ultimate()

	_update_animation(direction)


func _set_facing(dir: float) -> void:
	if dir == facing_dir:
		return
	facing_dir = dir
	sprite.flip_h = (facing_dir < 0.0)
	attack_area.position.x = abs(attack_area.position.x) * facing_dir


func _trigger_ability() -> void:
	can_use_ability = false
	_perform_attack("Ability", ABILITY_DAMAGE, ABILITY_KNOCKBACK, 0.22)
	await get_tree().create_timer(ABILITY_COOLDOWN).timeout
	if is_instance_valid(self):
		can_use_ability = true


func _trigger_ultimate() -> void:
	can_use_ultimate = false
	_perform_attack("Ultimate", ULTIMATE_DAMAGE, ULTIMATE_KNOCKBACK, 0.3)
	await get_tree().create_timer(ULTIMATE_COOLDOWN).timeout
	if is_instance_valid(self):
		can_use_ultimate = true


func _perform_attack(anim_name: String, dmg: int, kb: float, active_time: float) -> void:
	can_attack = false
	is_action_locked = true
	attack_timer.start()
	attack_area.monitoring = true

	_play_anim(anim_name)

	for body in attack_area.get_overlapping_bodies():
		_hit_target(body, dmg, kb)

	await get_tree().create_timer(active_time).timeout
	if is_instance_valid(self):
		attack_area.monitoring = false

	# Wait for the one-shot animation to finish before returning to movement animations
	if sprite.sprite_frames != null and sprite.sprite_frames.has_animation(anim_name):
		await sprite.animation_finished

	if is_instance_valid(self):
		is_action_locked = false


func _update_animation(direction: float) -> void:
	if is_action_locked or is_dead or sprite.sprite_frames == null:
		return

	if not is_on_floor():
		if velocity.y < -10.0:
			_play_anim("Jump")
		elif velocity.y > 10.0 and sprite.sprite_frames.has_animation("Fall"):
			_play_anim("Fall")
		else:
			_play_anim("Jump")
	elif is_crouching:
		if abs(direction) > 0.05 and sprite.sprite_frames.has_animation("CrouchWalk"):
			_play_anim("CrouchWalk")
		else:
			_play_anim("Crouch")
	elif abs(direction) > 0.05:
		if Input.is_action_pressed("run") and sprite.sprite_frames.has_animation("Run"):
			_play_anim("Run")
		elif sprite.sprite_frames.has_animation("Walk"):
			_play_anim("Walk")
		else:
			_play_anim("Run")
	else:
		_play_anim("Idle")


func _play_anim(anim_name: String) -> void:
	if sprite.sprite_frames == null or not sprite.sprite_frames.has_animation(anim_name):
		return
	if sprite.animation != anim_name or not sprite.is_playing():
		sprite.play(anim_name)


func _hit_target(target: Node2D, dmg: int = ATTACK_DAMAGE, kb: float = ATTACK_KNOCKBACK) -> void:
	if target.is_in_group("enemy") and target.has_method("take_damage"):
		var push_dir := Vector2(facing_dir, -0.25).normalized()
		target.take_damage(dmg, push_dir * kb)


func _on_attack_area_body_entered(body: Node2D) -> void:
	_hit_target(body)


func _on_attack_timer_timeout() -> void:
	can_attack = true


func take_damage(amount: int, knockback: Vector2 = Vector2.ZERO) -> void:
	if is_invincible or is_dead or health <= 0:
		return

	health = max(health - amount, 0)
	knockback_velocity = knockback
	health_changed.emit(health, MAX_HEALTH)

	if health <= 0:
		_die()
	else:
		_play_hurt_and_invincibility()


func _play_hurt_and_invincibility() -> void:
	is_invincible = true
	modulate.a = 0.5

	if sprite.sprite_frames != null and sprite.sprite_frames.has_animation("Hurt") and not is_action_locked:
		is_action_locked = true
		_play_anim("Hurt")
		await sprite.animation_finished
		if is_instance_valid(self):
			is_action_locked = false

	await get_tree().create_timer(INVINCIBILITY_DURATION).timeout
	if is_instance_valid(self):
		modulate.a = 1.0
		is_invincible = false


func _die() -> void:
	is_dead = true
	is_action_locked = true
	died.emit()

	if sprite.sprite_frames != null and sprite.sprite_frames.has_animation("Death"):
		_play_anim("Death")
		await sprite.animation_finished

	if is_instance_valid(self):
		get_tree().reload_current_scene()
