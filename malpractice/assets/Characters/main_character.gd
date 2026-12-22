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

# ---- Run animation speed ----
const RUN_ANIM_FPS_BONUS := 8.0

# ---- Interaction / Teleport ----
const INTERACT_POSITION := Vector2(3500.0, 0.0)
const INTERACT_DESTINATION := Vector2(6450.0, 0.0)
const INTERACT_POSITION_2 := Vector2(7950.0, 0.0)
const INTERACT_DESTINATION_2 := Vector2(9400.0, 0.0)
const INTERACT_RANGE := 120.0

@export var sprite: AnimatedSprite2D

@onready var attack_area: Area2D = $AttackArea
@onready var attack_timer: Timer = $AttackCooldown

var health: int = MAX_HEALTH
var health_bar: HealthBar
var facing_dir: float = 1.0

var can_attack: bool = true
var can_use_ability: bool = true
var can_use_ultimate: bool = true

var is_action_locked: bool = false
var is_crouching: bool = false
var is_invincible: bool = false
var is_dead: bool = false
var knockback_velocity: Vector2 = Vector2.ZERO

var interact_prompt: Label
var can_interact: bool = false

var _anim_lookup: Dictionary = {}
var _base_walk_fps: float = 10.0


func _ready() -> void:
	if sprite == null:
		sprite = find_child("Main_Character_normal", true, false) as AnimatedSprite2D

	_build_anim_lookup()

	if sprite != null and sprite.sprite_frames != null:
		var attack_anim := _resolve_anim("attack")
		if attack_anim != "":
			sprite.sprite_frames.set_animation_loop(attack_anim, false)
		var walk_anim := _resolve_anim("walk")
		if walk_anim != "":
			sprite.sprite_frames.set_animation_loop(walk_anim, true)
			_base_walk_fps = max(sprite.sprite_frames.get_animation_speed(walk_anim), 1.0)
		var idle_anim := _get_idle_anim()
		if idle_anim != "":
			sprite.sprite_frames.set_animation_loop(idle_anim, true)

	add_to_group("player")
	health_bar = HealthBar.new()
	health_bar.offset = Vector2(-20, -100)
	add_child(health_bar)
	health_bar.set_health(health, MAX_HEALTH)
	health_changed.connect(health_bar.set_health)
	health_changed.emit(health, MAX_HEALTH)

	attack_area.monitoring = false
	attack_area.body_entered.connect(_on_attack_area_body_entered)
	attack_timer.timeout.connect(_on_attack_timer_timeout)
	if sprite == null:
		push_warning("Player sprite not found. Assign it in the Inspector.")
	elif sprite.sprite_frames != null:
		for a in ["walk", "jump", "attack", "dead"]:
			if _resolve_anim(a) == "":
				push_warning("Missing animation: " + a)

	# ---- Create the interaction popup label ----
	interact_prompt = Label.new()
	interact_prompt.text = "Press E to interact"
	interact_prompt.top_level = true
	interact_prompt.position = INTERACT_POSITION - Vector2(60, 30)
	interact_prompt.visible = false
	add_child(interact_prompt)


func _build_anim_lookup() -> void:
	_anim_lookup.clear()
	if sprite == null or sprite.sprite_frames == null:
		return
	for a in sprite.sprite_frames.get_animation_names():
		_anim_lookup[a.to_lower()] = a


func _resolve_anim(requested: String) -> String:
	if _anim_lookup.is_empty():
		_build_anim_lookup()
	var key := requested.to_lower()
	if _anim_lookup.has(key):
		return _anim_lookup[key]
	for k in _anim_lookup.keys():
		if k.begins_with(key) or key.begins_with(k):
			return _anim_lookup[k]
	return ""


func _get_idle_anim() -> String:
	var a := _resolve_anim("idle")
	if a != "":
		return a
	for alias in ["stand", "still", "default"]:
		a = _resolve_anim(alias)
		if a != "":
			return a
	return ""


func _physics_process(delta: float) -> void:
	if is_dead:
		return

	# Add gravity
	if not is_on_floor():
		velocity += get_gravity() * delta

	# Handle crouch
	is_crouching = Input.is_action_pressed("crouch") and is_on_floor() and not is_action_locked

	# Handle jump
	if Input.is_action_just_pressed("jump") and is_on_floor() and not is_crouching and not is_action_locked:
		velocity.y = JUMP_VELOCITY

	# Get left/right input
	var direction := Input.get_axis("move_left", "move_right")
	if direction != 0.0:
		_set_facing(sign(direction))

	# Choose speed based on crouch / run / walk
	var move_speed := SPEED
	if is_crouching:
		move_speed = CROUCH_SPEED
	elif Input.is_action_pressed("run"):
		move_speed = RUN_SPEED

	# Allow horizontal movement while punching/attacking
	if direction != 0.0:
		velocity.x = direction * move_speed
	else:
		velocity.x = 0.0

	# Apply knockback and decay it smoothly
	velocity += knockback_velocity
	knockback_velocity = knockback_velocity.lerp(Vector2.ZERO, KNOCKBACK_FRICTION * delta)

	move_and_slide()

	# Remove knockback impulse before next frame's calculation
	velocity -= knockback_velocity

	# Handle combat & special actions
	if not is_action_locked:
		if Input.is_action_just_pressed("basic attack") and can_attack:
			_perform_attack("attack", ATTACK_DAMAGE, ATTACK_KNOCKBACK, ATTACK_ACTIVE_TIME)
		elif Input.is_action_just_pressed("ability") and can_use_ability:
			_trigger_ability()
		elif Input.is_action_just_pressed("ultimate") and can_use_ultimate:
			_trigger_ultimate()

	# ---- Interaction handling ----
	_handle_interaction()

	_update_animation(direction)


func _handle_interaction() -> void:
	if interact_prompt == null:
		return

	var distance := global_position.distance_to(INTERACT_POSITION)
	can_interact = distance <= INTERACT_RANGE and not is_dead

	interact_prompt.visible = can_interact

	if can_interact and Input.is_action_just_pressed("interact"):
		_teleport_to_destination()


func _teleport_to_destination() -> void:
	global_position = INTERACT_DESTINATION
	velocity = Vector2.ZERO
	knockback_velocity = Vector2.ZERO
	var cam := get_node_or_null("Camera2D")
	if cam != null:
		cam.reset_smoothing()


func _set_facing(dir: float) -> void:
	if dir == facing_dir:
		return
	facing_dir = dir
	if sprite != null:
		sprite.flip_h = (facing_dir < 0.0)
	attack_area.position.x = abs(attack_area.position.x) * facing_dir


func _trigger_ability() -> void:
	can_use_ability = false
	_perform_attack("attack", ABILITY_DAMAGE, ABILITY_KNOCKBACK, 0.22)
	await get_tree().create_timer(ABILITY_COOLDOWN).timeout
	if is_instance_valid(self):
		can_use_ability = true


func _trigger_ultimate() -> void:
	can_use_ultimate = false
	_perform_attack("attack", ULTIMATE_DAMAGE, ULTIMATE_KNOCKBACK, 0.3)
	await get_tree().create_timer(ULTIMATE_COOLDOWN).timeout
	if is_instance_valid(self):
		can_use_ultimate = true


func _perform_attack(anim_name: String, dmg: int, kb: float, active_time: float) -> void:
	can_attack = false
	is_action_locked = true
	attack_timer.start()
	attack_area.monitoring = true

	if sprite != null:
		sprite.speed_scale = 1.0

	var resolved := _resolve_anim(anim_name)
	if resolved != "":
		_play_anim(resolved)

	for body in attack_area.get_overlapping_bodies():
		_hit_target(body, dmg, kb)

	await get_tree().create_timer(active_time).timeout
	if not is_instance_valid(self):
		return
	attack_area.monitoring = false

	var waited := 0.0
	while sprite != null and sprite.is_playing() and sprite.animation == resolved and waited < 1.0:
		await get_tree().process_frame
		waited += get_process_delta_time()

	if is_instance_valid(self) and not is_dead:
		is_action_locked = false


func _update_animation(direction: float) -> void:
	if sprite == null or sprite.sprite_frames == null:
		return

	if is_action_locked or is_dead:
		sprite.speed_scale = 1.0
		return

	if not is_on_floor():
		if abs(velocity.y) > 10.0:
			sprite.speed_scale = 1.0
			_play_anim("jump")
	elif abs(direction) > 0.05:
		_play_anim("walk")
		var is_running := Input.is_action_pressed("run") and not is_crouching
		if is_running:
			sprite.speed_scale = (_base_walk_fps + RUN_ANIM_FPS_BONUS) / _base_walk_fps
		else:
			sprite.speed_scale = 1.0
	else:
		sprite.speed_scale = 1.0
		var idle_anim := _get_idle_anim()
		if idle_anim != "":
			_play_anim(idle_anim)
		else:
			var walk_anim := _resolve_anim("walk")
			if walk_anim != "":
				if sprite.animation != walk_anim:
					sprite.play(walk_anim)
				sprite.pause()
				sprite.frame = 0
			else:
				sprite.pause()


func _play_anim(anim_name: String) -> void:
	if sprite == null or sprite.sprite_frames == null:
		return
	var resolved := _resolve_anim(anim_name)
	if resolved == "":
		return
	if sprite.animation != resolved or not sprite.is_playing():
		sprite.play(resolved)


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
		_start_invincibility()


func _start_invincibility() -> void:
	is_invincible = true
	modulate.a = 0.5
	await get_tree().create_timer(INVINCIBILITY_DURATION).timeout
	if is_instance_valid(self):
		modulate.a = 1.0
		is_invincible = false


func _die() -> void:
	is_dead = true
	is_action_locked = true
	died.emit()

	if sprite != null:
		sprite.speed_scale = 1.0

	if sprite != null and sprite.sprite_frames != null:
		var dead_anim := "dead"
		if not sprite.sprite_frames.has_animation(dead_anim):
			for a in sprite.sprite_frames.get_animation_names():
				if a.to_lower().begins_with("dead"):
					dead_anim = a
					break
		if sprite.sprite_frames.has_animation(dead_anim):
			sprite.sprite_frames.set_animation_loop(dead_anim, false)
			sprite.play(dead_anim)

			var waited := 0.0
			while sprite.is_playing() and waited < 1.2:
				await get_tree().process_frame
				waited += get_process_delta_time()

	if is_instance_valid(self):
		var ui := get_tree().get_first_node_in_group("game_ui")
		if ui != null and ui.has_method("show_death_screen"):
			ui.show_death_screen()
		else:
			get_tree().reload_current_scene()
