extends CanvasLayer

const IMG_DIR := "res://assets/cutscene/"
const FADE_TIME := 0.45

# Each beat: 1 image, or multiple frames (like the 3 shot frames)
var beats: Array = [
	{
		"name": "Dude getting shot",
		"files": ["shot_1.png", "shot_2.png", "shot_3.png"],
		"frame_time": 0.35,
		"hold": 1.5
	},
	{
		"name": "Dude on the bed",
		"files": ["bed.png"],
		"hold": 1.8
	},
	{
		"name": "Dude immediately healing",
		"files": ["healing.png"],
		"hold": 1.8
	},
	{
		"name": "Captured by the government in a white room",
		"files": ["white_room.png"],
		"hold": 2.0
	},
	{
		"name": "Using his body parts to kill everybody",
		"files": ["body_parts_kill.png"],
		"hold": 2.0
	},
	{
		"name": "Big boss releasing a bunch of monsters",
		"files": ["boss_monsters.png"],
		"hold": 2.0
	}
]

var root: Control
var image_rect: TextureRect
var placeholder_bg: ColorRect
var caption_label: Label
var fade_rect: ColorRect
var skip_label: Label
var skip_requested: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 100
	get_tree().paused = true
	_build_ui()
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

	caption_label = Label.new()
	caption_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	caption_label.add_theme_font_size_override("font_size", 32)
	caption_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(caption_label)
	caption_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	caption_label.offset_left = 60
	caption_label.offset_right = -60
	caption_label.offset_top = 60
	caption_label.offset_bottom = -60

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
			caption_label.visible = true
			caption_label.text = "[ Scene %d: %s ]\n\nDrop images into %s:\n%s" % [
				i + 1, beat["name"], IMG_DIR, ", ".join(files)
			]
		else:
			placeholder_bg.visible = false
			caption_label.visible = false
			image_rect.texture = loaded[0]

		# Phase in from black
		await _fade(1.0, 0.0, FADE_TIME)

		if skip_requested:
			break

		# Flash through multiple frames (the 3 shot frames)
		if loaded.size() > 1:
			var frame_time: float = beat.get("frame_time", 0.35)
			for frame_idx in range(1, loaded.size()):
				await _wait_or_skip(frame_time)
				if skip_requested:
					break
				image_rect.texture = loaded[frame_idx]

		# Hold on this scene
		await _wait_or_skip(float(beat.get("hold", 1.5)))

		if skip_requested:
			break

		# Phase out to black before next scene
		await _fade(0.0, 1.0, FADE_TIME)
		await _wait_or_skip(0.1)

	# Fade out complete, start gameplay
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
