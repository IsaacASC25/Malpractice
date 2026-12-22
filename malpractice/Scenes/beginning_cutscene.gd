extends CanvasLayer

const IMG_DIR := "res://assets/cutscene/"
const FADE_TIME := 0.6

var beats: Array = [
	{
		"name": "Beginning chase",
		"files": ["Beginning chase.png"],
		"context": "Ambushed and gunned down in the alley, he is left for dead.",
		"hold": 4.0
	},
	{
		"name": "Hospital slump",
		"files": ["Hospital slump.png"],
		"context": "He wakes up in a hospital bed—broken, slumped, barely holding on.",
		"hold": 4.0
	},
	{
		"name": "Sees Regeneration",
		"files": ["Sees Regeneration.png"],
		"context": "Suddenly his wounds begin to stitch themselves back together. He heals.",
		"hold": 4.0
	},
	{
		"name": "Containment room",
		"files": ["Containment room.png"],
		"context": "The government captures him and locks him inside a sterile white room.",
		"hold": 4.2
	},
	{
		"name": "Running with arm",
		"files": ["Running with arm.png"],
		"context": "They should have left him in the dark. He tears through his restraints.",
		"hold": 4.2
	},
	{
		"name": "Boss reveal",
		"files": ["Boss reveal.png"],
		"context": "But something far worse is waiting—a boss unleashing an army of monsters.",
		"hold": 4.2
	}
]

var root: Control
var image_rect: TextureRect
var placeholder_bg: ColorRect
var placeholder_label: Label
var context_bg: ColorRect
var context_label: Label
var fade_rect: ColorRect
var skip_label: Label
var skip_requested: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 100
	add_to_group("intro_cutscene")
	_build_ui()
	root.visible = false

	# If respawning, remove cutscene and never pause the game
	if Engine.get_meta("skip_cutscene", false):
		queue_free()
		return

	# Wait one frame so GameUI exists, then start only if no GameUI is present
	await get_tree().process_frame
	if get_tree().get_first_node_in_group("game_ui") == null:
		start_cutscene()


func start_cutscene() -> void:
	if Engine.get_meta("skip_cutscene", false):
		queue_free()
		get_tree().paused = false
		return

	root.visible = true
	get_tree().paused = true
	_play_intro()


func _build_ui() -> void:
	root = Control.new()
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var bg := ColorRect.new()
	bg.color = Color.BLACK
	root.add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	placeholder_bg = ColorRect.new()
	placeholder_bg.color = Color(0.12, 0.12, 0.16, 1.0)
	root.add_child(placeholder_bg)
	placeholder_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	image_rect = TextureRect.new()
	image_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	root.add_child(image_rect)
	image_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	placeholder_label = Label.new()
	placeholder_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	placeholder_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	placeholder_label.add_theme_font_size_override("font_size", 32)
	placeholder_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(placeholder_label)
	placeholder_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	placeholder_label.offset_left = 60
	placeholder_label.offset_right = -60
	placeholder_label.offset_top = 60
	placeholder_label.offset_bottom = -60

	context_bg = ColorRect.new()
	context_bg.color = Color(0, 0, 0, 0.6)
	root.add_child(context_bg)
	context_bg.anchor_left = 0.12
	context_bg.anchor_right = 0.88
	context_bg.anchor_top = 0.66
	context_bg.anchor_bottom = 0.86

	context_label = Label.new()
	context_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	context_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	context_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	context_label.add_theme_font_size_override("font_size", 26)
	context_label.add_theme_color_override("font_color", Color.WHITE)
	context_label.add_theme_color_override("font_outline_color", Color.BLACK)
	context_label.add_theme_constant_override("outline_size", 8)
	root.add_child(context_label)
	context_label.anchor_left = 0.12
	context_label.anchor_right = 0.88
	context_label.anchor_top = 0.66
	context_label.anchor_bottom = 0.86
	context_label.offset_left = 16
	context_label.offset_right = -16
	context_label.offset_top = 12
	context_label.offset_bottom = -12

	skip_label = Label.new()
	skip_label.text = "Press E or SPACE to skip"
	skip_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	skip_label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	skip_label.modulate = Color(1, 1, 1, 0.7)
	root.add_child(skip_label)
	skip_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	skip_label.offset_right = -20
	skip_label.offset_bottom = -16

	fade_rect = ColorRect.new()
	fade_rect.color = Color(0, 0, 0, 1)
	root.add_child(fade_rect)
	fade_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _play_intro() -> void:
	fade_rect.color.a = 1.0

	for i in range(beats.size()):
		if skip_requested:
			break

		var beat: Dictionary = beats[i]
		var files: Array = beat["files"]

		var loaded: Array[Texture2D] = []
		for f in files:
			var path: String = IMG_DIR + f
			if ResourceLoader.exists(path):
				var tex := load(path) as Texture2D
				if tex != null:
					loaded.append(tex)

		if loaded.is_empty():
			image_rect.texture = null
			placeholder_bg.visible = true
			placeholder_label.visible = true
			placeholder_label.text = "[ Scene %d: %s ]" % [i + 1, beat["name"]]
		else:
			placeholder_bg.visible = false
			placeholder_label.visible = false
			image_rect.texture = loaded[0]

		context_bg.visible = true
		context_label.visible = true
		context_label.text = beat.get("context", "")

		await _fade(1.0, 0.0, FADE_TIME)

		if skip_requested:
			break

		await _wait_or_skip(float(beat.get("hold", 4.0)))

		if skip_requested:
			break

		await _fade(0.0, 1.0, FADE_TIME)
		await _wait_or_skip(0.15)

	# Mark cutscene as done so respawn skips it
	Engine.set_meta("skip_cutscene", true)
	get_tree().paused = false
	queue_free()


func _wait_or_skip(seconds: float) -> void:
	var elapsed := 0.0
	while elapsed < seconds:
		if skip_requested:
			return
		if Input.is_action_just_pressed("interact") or Input.is_action_just_pressed("ui_accept") or Input.is_action_just_pressed("ui_cancel"):
			skip_requested = true
			return
		await get_tree().process_frame
		elapsed += get_process_delta_time()


func _fade(from_a: float, to_a: float, duration: float) -> void:
	fade_rect.color.a = from_a
	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(fade_rect, "color:a", to_a, duration)
	await tw.finished
